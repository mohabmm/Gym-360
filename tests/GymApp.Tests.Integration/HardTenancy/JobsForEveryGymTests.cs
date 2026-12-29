using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Application.Tenancy;
using GymApp.Common.Domain;
using GymApp.Common.Infrastructure.Outbox;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Infrastructure.Data;
using GymApp.Modules.Communication.Infrastructure.Data;
using GymApp.Modules.Scheduling.IntegrationEvents;
using MediatR;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.HardTenancy;

/// <summary>
/// The nightly and every-few-seconds jobs on the deployed setup: they must reach every gym, in its
/// own tables, and one gym in trouble must never cost another gym its money or sessions.
/// </summary>
public sealed class JobsForEveryGymTests : HardTenancyTest
{
    private const string OutboxJob = nameof(ProcessOutboxMessagesJob);
    private const string ExpiryJob = "ProcessExpiredSessionPackagesJob";

    public JobsForEveryGymTests(HardTenancyWebAppFactory factory) : base(factory) { }

    private async Task<GymRegistration> OpenGymThatEndsPackagesAsync()
    {
        var gym = await OpenGymAsync();
        using var scope = Factory.Services.CreateScope();
        var result = await scope.ServiceProvider.GetRequiredService<IFeatureFlagAdminService>().SetOverrideAsync(
            gym.GymId, new FlagOverrideChange(FeatureKeys.PtAutoExpiry, true, null), new AdminActor(Guid.NewGuid(), "test"));
        result.IsSuccess.Should().BeTrue();
        return gym;
    }

    private async Task<SessionPackage> SellAsync(GymRegistration gym, DateTime? expiresAt)
    {
        var package = BillingRecords.Package(gym, expiresAt);
        await Factory.SaveAsync(gym, package);
        return package;
    }

    private async Task<PackageStatus> StatusOfAsync(GymRegistration gym, SessionPackage package) =>
        (await Factory.LoadPackageAsync(gym, package.Id)).Status;

    /// <summary>The coach logged this package's session; Billing hears of it through the gym's outbox.</summary>
    private async Task TrainAsync(GymRegistration gym, SessionPackage package) =>
        await QueueAsync(gym, new SessionCompletedIntegrationEvent(
            Guid.NewGuid(), package.TrainerId, package.MemberId, gym.GymId));

    private async Task QueueAsync(GymRegistration gym, IIntegrationEvent message)
    {
        using var scope = Factory.ScopeFor(gym);
        scope.ServiceProvider.GetRequiredService<IIntegrationEventPublisher>().Enqueue(message);
        await scope.ServiceProvider.GetRequiredService<BillingDbContext>().SaveChangesAsync();
    }

    [Fact]
    public async Task Packages_past_their_end_date_end_in_every_gym_that_wants_it_and_nowhere_else()
    {
        var yesterday = DateTime.UtcNow.AddDays(-1);
        var (first, second, keepsThem) =
            (await OpenGymThatEndsPackagesAsync(), await OpenGymThatEndsPackagesAsync(), await OpenGymAsync());
        var (endedInFirst, endedInSecond) = (await SellAsync(first, yesterday), await SellAsync(second, yesterday));
        var (stillRunning, noEndDate) = (await SellAsync(first, DateTime.UtcNow.AddDays(1)), await SellAsync(first, null));
        var kept = await SellAsync(keepsThem, yesterday);

        await RunJobAsync(ExpiryJob);

        (await StatusOfAsync(first, endedInFirst)).Should().Be(PackageStatus.Expired);
        (await StatusOfAsync(second, endedInSecond)).Should().Be(PackageStatus.Expired);
        (await StatusOfAsync(first, stillRunning)).Should().Be(PackageStatus.Active);
        (await StatusOfAsync(first, noEndDate)).Should().Be(PackageStatus.Active);
        (await StatusOfAsync(keepsThem, kept)).Should().Be(PackageStatus.Active, "that gym has the setting off");
    }

    [Fact]
    public async Task One_gyms_broken_table_does_not_stop_packages_ending_in_the_next_gym()
    {
        var (broken, healthy) = (await OpenGymAsync(), await OpenGymThatEndsPackagesAsync());
        var package = await SellAsync(healthy, DateTime.UtcNow.AddDays(-1));

        await using (await BrokenTable.TakeAsync(SqlAsync, $"{broken.SchemaPrefix}_billing", "session_packages"))
            await RunJobAsync(ExpiryJob);

        (await StatusOfAsync(healthy, package)).Should().Be(PackageStatus.Expired);
    }

    [Fact]
    public async Task A_logged_session_comes_off_the_package_in_its_own_gym()
    {
        var (first, second) = (await OpenGymAsync(), await OpenGymAsync());
        var (trained, untouched) = (await SellAsync(first, null), await SellAsync(second, null));
        await TrainAsync(first, trained);

        await RunJobAsync(OutboxJob);
        await RunJobAsync(OutboxJob);

        (await Factory.LoadPackageAsync(first, trained.Id)).RemainingSessions.Should().Be(9);
        (await Factory.LoadPackageAsync(second, untouched.Id)).RemainingSessions.Should().Be(10);
    }

    [Fact]
    public async Task One_gyms_broken_outbox_does_not_stop_sessions_counting_in_the_next_gym()
    {
        var (broken, healthy) = (await OpenGymAsync(), await OpenGymAsync());
        var package = await SellAsync(healthy, null);
        await TrainAsync(healthy, package);

        await using (await BrokenTable.TakeAsync(SqlAsync, $"{broken.SchemaPrefix}_outbox", "outbox_messages"))
            await RunJobAsync(OutboxJob);

        (await Factory.LoadPackageAsync(healthy, package.Id)).RemainingSessions.Should().Be(9);
    }

    // One part of the work fails and is tried again: the part that worked must not run a second time.
    [Fact]
    public async Task A_session_counted_only_on_the_third_try_rings_the_members_phone_once()
    {
        var gym = await OpenGymAsync();
        var package = await SellAsync(gym, null);
        await TrainAsync(gym, package);

        await using (await BrokenTable.TakeAsync(SqlAsync, $"{gym.SchemaPrefix}_billing", "session_packages"))
        {
            await RunJobAsync(OutboxJob);
            await RunJobAsync(OutboxJob);
        }
        await RunJobAsync(OutboxJob);

        (await Factory.LoadPackageAsync(gym, package.Id)).RemainingSessions.Should().Be(9);
        using var scope = Factory.ScopeFor(gym);
        (await scope.ServiceProvider.GetRequiredService<CommunicationDbContext>().Notifications.Select(n => n.UserId).ToListAsync())
            .Should().Equal(new[] { package.MemberId }, "the member hears of it once; the coach wrote it down and hears nothing (C-25)");
    }

    // A payment that cannot be saved stayed in memory and was saved again with whatever came next,
    // so every later session and payment of that gym failed with it, five times, and was dropped.
    [Fact]
    public async Task A_payment_that_cannot_be_saved_does_not_take_the_sessions_after_it_down()
    {
        var gym = await OpenGymAsync();
        var package = await SellAsync(gym, null);
        await QueueAsync(gym, new UnsavablePayment(gym.GymId));
        await TrainAsync(gym, package);

        await RunJobAsync(OutboxJob);

        (await Factory.LoadPackageAsync(gym, package.Id)).RemainingSessions.Should().Be(9);
        var outbox = Factory.ScopeFor(gym).ServiceProvider.GetRequiredService<OutboxDbContext>();
        var failed = await outbox.OutboxMessages.SingleAsync(m => m.Type == nameof(UnsavablePayment));
        failed.ProcessedOnUtc.Should().BeNull("it is tried again");
        failed.RetryCount.Should().Be(1);
        failed.Error.Should().NotBeNullOrEmpty();
    }

    // A release removes a kind of message while some are still waiting in a gym's outbox.
    [Fact]
    public async Task A_message_of_a_kind_that_was_removed_is_set_aside_and_the_next_ones_still_arrive()
    {
        var gym = await OpenGymAsync();
        var package = await SellAsync(gym, null);
        await QueueAsync(gym, new UnsavablePayment(gym.GymId));
        await SqlAsync($@"UPDATE {gym.SchemaPrefix}_outbox.outbox_messages
            SET Content = REPLACE(Content, '{nameof(UnsavablePayment)}', 'RemovedLastRelease') WHERE Type = '{nameof(UnsavablePayment)}'");
        await TrainAsync(gym, package);

        await RunJobAsync(OutboxJob);

        (await Factory.LoadPackageAsync(gym, package.Id)).RemainingSessions.Should().Be(9);
        var outbox = Factory.ScopeFor(gym).ServiceProvider.GetRequiredService<OutboxDbContext>();
        var removed = await outbox.OutboxMessages.SingleAsync(m => m.Type == nameof(UnsavablePayment));
        removed.ProcessedOnUtc.Should().NotBeNull("it can never be read, so it is not tried again");
        removed.Error.Should().NotBeNullOrEmpty();
    }

    [Fact]
    public async Task A_message_that_never_works_is_given_up_after_five_tries_and_keeps_its_error()
    {
        var gym = await OpenGymAsync();
        await QueueAsync(gym, new UnsavablePayment(gym.GymId));

        for (var attempt = 0; attempt < 7; attempt++)
            await RunJobAsync(OutboxJob);

        var outbox = Factory.ScopeFor(gym).ServiceProvider.GetRequiredService<OutboxDbContext>();
        var failed = await outbox.OutboxMessages.SingleAsync(m => m.Type == nameof(UnsavablePayment));
        failed.RetryCount.Should().Be(5);
        failed.ProcessedOnUtc.Should().NotBeNull();
        failed.Error.Should().NotBeNullOrEmpty();
    }
}

/// <summary>A message whose handler tries to save a payment the database refuses (receipt number too long).</summary>
public sealed record UnsavablePayment(Guid GymId) : IIntegrationEvent;

public sealed class UnsavablePaymentHandler(BillingDbContext billing) : INotificationHandler<UnsavablePayment>
{
    public async Task Handle(UnsavablePayment message, CancellationToken cancellationToken)
    {
        var payment = BillingRecords.Payment(new GymRegistration { GymId = message.GymId }, 100m);
        billing.Payments.Add(payment);
        billing.Entry(payment).Property(p => p.ReceiptNumber).CurrentValue = new string('9', 60);
        await billing.SaveChangesAsync(cancellationToken);
    }
}
