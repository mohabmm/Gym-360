using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Application.Messaging;
using GymApp.Modules.Billing.Application.Abstractions;
using GymApp.Modules.Billing.Application.IntegrationEvents;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Billing.Domain.ValueObjects;
using GymApp.Modules.Billing.IntegrationEvents;
using GymApp.Modules.Scheduling.IntegrationEvents;
using static GymApp.Tests.Application.Billing.BillingSamples;

namespace GymApp.Tests.Application.Billing;

/// <summary>
/// Cancelling too late costs the member one session (founder decision Q5), once, even when the
/// event is delivered again.
/// </summary>
public class SessionLateCancelledIntegrationEventHandlerTests
{
    private static readonly Guid SessionId = Guid.NewGuid();

    private readonly ISessionPackageRepository _packages = Substitute.For<ISessionPackageRepository>();
    private readonly ITrainerEarningsRepository _earnings = Substitute.For<ITrainerEarningsRepository>();
    private readonly IFeatureFlagService _settings = Substitute.For<IFeatureFlagService>();
    private readonly IBillingUnitOfWork _unitOfWork = Substitute.For<IBillingUnitOfWork>();
    private readonly IIntegrationEventPublisher _events = Substitute.For<IIntegrationEventPublisher>();

    private Task LateCancelAsync() =>
        new SessionLateCancelledIntegrationEventHandler(_packages, _earnings, _settings, _unitOfWork, _events)
            .Handle(new SessionLateCancelledIntegrationEvent(SessionId, Coach, Member, Gym, Member), CancellationToken.None);

    private SessionPackage CurrentPackage(int sessions)
    {
        var package = PaidPackage(sessions);
        _packages.GetActiveByMemberAndTrainerAsync(new PackageParticipants(Gym, Member, Coach), Arg.Any<CancellationToken>())
            .Returns(package);
        return package;
    }

    [Fact]
    public async Task It_takes_one_session_off_the_package_and_sends_the_renewal_reminder_that_falls_due()
    {
        var package = CurrentPackage(sessions: 2);

        await LateCancelAsync();

        package.RemainingSessions.Should().Be(1);
        package.UsageHistory.Should().ContainSingle(u => u.SessionId == SessionId && u.UsageType == PackageUsageType.LateCancelled);
        _packages.Received(1).Update(package);
        _events.Received(1).Enqueue(Arg.Is<SessionPackageMilestoneReachedIntegrationEvent>(e => e.PackageId == package.Id && e.Remaining == 1));
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    // The same hole "session completed" had: each package only knows its own sessions, so a second
    // delivery after the first package was used up took a session off the member's next package.
    [Fact]
    public async Task Delivered_again_after_the_first_package_was_used_up_it_does_not_touch_the_next_package()
    {
        var first = PaidPackage(sessions: 1);
        first.RecordLateCancelUsage(SessionId);
        _packages.FindByUsageSessionAsync(new PackageSessionRef(Gym, SessionId), Arg.Any<CancellationToken>()).Returns(first);
        var next = CurrentPackage(sessions: 8);

        await LateCancelAsync();

        next.RemainingSessions.Should().Be(8);
    }

    // Founder's decision of 27 December 2026: the member loses the session, the coach earns nothing.
    [Fact]
    public async Task The_coach_earns_nothing_for_a_late_cancel_unless_the_gym_chose_to_pay_it()
    {
        CoachRateIs(150m);
        var package = CurrentPackage(sessions: 4);

        await LateCancelAsync();

        package.RemainingSessions.Should().Be(3);
        await _earnings.DidNotReceiveWithAnyArgs().AddAsync(default!, default);
    }

    [Fact]
    public async Task A_gym_that_pays_late_cancels_pays_the_coach_once()
    {
        GymPaysLateCancels();
        CoachRateIs(150m);
        CurrentPackage(sessions: 4);

        await LateCancelAsync();
        _earnings.ExistsForSessionAsync(Gym, Coach, SessionId, Arg.Any<CancellationToken>()).Returns(true);
        await LateCancelAsync();

        await _earnings.Received(1).AddAsync(
            Arg.Is<TrainerEarningsRecord>(r => r.TrainerId == Coach && r.SessionId == SessionId && r.RateApplied == 150m),
            Arg.Any<CancellationToken>());
    }

    private void CoachRateIs(decimal rate) =>
        _earnings.GetTrainerRateAsync(Gym, Coach, Arg.Any<CancellationToken>()).Returns(rate);

    private void GymPaysLateCancels() =>
        _settings.IsEnabledAsync(Gym, FeatureKeys.PtLateCancelPaysCoach, Arg.Any<CancellationToken>()).Returns(true);

    // The coach is paid out of the session the member lost. No package: no session was lost.
    [Fact]
    public async Task Even_a_gym_that_pays_late_cancels_pays_nothing_when_the_member_had_no_session_to_lose()
    {
        GymPaysLateCancels();
        CoachRateIs(150m);

        await LateCancelAsync();

        _packages.DidNotReceiveWithAnyArgs().Update(default!);
        await _earnings.DidNotReceiveWithAnyArgs().AddAsync(default!, default);
    }

    [Fact]
    public async Task A_coach_without_a_rate_earns_nothing_for_a_late_cancel()
    {
        GymPaysLateCancels();
        CurrentPackage(sessions: 4);

        await LateCancelAsync();

        await _earnings.DidNotReceiveWithAnyArgs().AddAsync(default!, default);
    }
}
