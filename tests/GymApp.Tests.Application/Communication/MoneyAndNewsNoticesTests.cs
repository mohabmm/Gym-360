using GymApp.Common.Application.FeatureFlags;
using GymApp.Modules.Billing.IntegrationEvents;
using GymApp.Modules.Communication.Application.Abstractions;
using GymApp.Modules.Communication.Application.Commands.RemoveDeviceToken;
using GymApp.Modules.Communication.Application.Contracts;
using GymApp.Modules.Communication.Application.IntegrationEventHandlers;
using GymApp.Modules.Communication.Application.Notifications;
using GymApp.Modules.Communication.Domain.Entities;
using GymApp.Modules.Communication.Domain.Enums;
using GymApp.Modules.Communication.Domain.Repositories;
using GymApp.Modules.Gyms.IntegrationEvents;
using GymApp.Modules.Gyms.Shared;
using GymApp.Modules.Identity.Shared;
using Microsoft.Extensions.Logging.Abstractions;

namespace GymApp.Tests.Application.Communication;

/// <summary>
/// "Payment received" and new announcements: kept in the person's list and pushed to their phone,
/// and only for the people they concern.
/// </summary>
public sealed class MoneyAndNewsNoticesTests
{
    private static readonly Guid Gym = Guid.NewGuid();
    private static readonly Guid Member = Guid.NewGuid();
    private static readonly Guid Coach = Guid.NewGuid();
    private static readonly Guid Desk = Guid.NewGuid();

    private readonly IFeatureFlagService _flags = Substitute.For<IFeatureFlagService>();
    private readonly IGymMembershipChecker _roster = Substitute.For<IGymMembershipChecker>();
    private readonly IGymDeskLookup _desk = Substitute.For<IGymDeskLookup>();
    private readonly IPushNotificationService _push = Substitute.For<IPushNotificationService>();
    private readonly PtNotifier _notifier;
    private readonly List<Notification> _received = new();

    public MoneyAndNewsNoticesTests()
    {
        _flags.IsEnabledAsync(Gym, Arg.Any<string>(), Arg.Any<CancellationToken>()).Returns(true);
        _roster.GetMemberIdsAsync(Gym, Arg.Any<CancellationToken>()).Returns(new[] { Member });
        _roster.GetTrainerIdsAsync(Gym, Arg.Any<CancellationToken>()).Returns(new[] { Coach });
        _desk.GetDeskUserIdsAsync(Gym, Arg.Any<CancellationToken>()).Returns(new[] { Desk });
        var inbox = Substitute.For<INotificationRepository>();
        inbox.AddAsync(Arg.Do<Notification>(_received.Add), Arg.Any<CancellationToken>());
        _notifier = new PtNotifier(
            inbox,
            Substitute.For<INotificationPreferenceRepository>(),
            new PtPushSender(_push, NullLogger<PtPushSender>.Instance),
            Substitute.For<IUserDisplayLookup>(),
            Substitute.For<ICommunicationUnitOfWork>());
    }

    private Task PublishAsync(string audience) =>
        new AnnouncementPublishedIntegrationEventHandler(_flags, _roster, _desk, _notifier)
            .Handle(new AnnouncementPublishedIntegrationEvent(Gym, Guid.NewGuid(), "Pool closed", audience), CancellationToken.None);

    private Task PayAsync(decimal amount) =>
        new PaymentReceivedIntegrationEventHandler(_flags, _notifier)
            .Handle(new PaymentReceivedIntegrationEvent(Guid.NewGuid(), Gym, Member, amount), CancellationToken.None);

    private async Task ShouldBePushedToAsync(params Guid[] people)
    {
        _received.Select(n => n.UserId).Should().BeEquivalentTo(people);
        await _push.ReceivedWithAnyArgs(people.Length).SendAsync(default, default!, default);
        foreach (var person in people)
            await _push.Received(1).SendAsync(person, Arg.Any<PushContent>(), Arg.Any<CancellationToken>());
    }

    public static TheoryData<string, Guid[]> Audiences => new()
    {
        { AnnouncementAudiences.Members, new[] { Member } },
        { AnnouncementAudiences.Trainers, new[] { Coach } },
        { AnnouncementAudiences.Staff, new[] { Desk } },
        { AnnouncementAudiences.All, new[] { Member, Coach, Desk } },
    };

    [Theory]
    [MemberData(nameof(Audiences))]
    public async Task An_announcement_reaches_the_people_it_was_written_for(string audience, Guid[] readers)
    {
        await PublishAsync(audience);

        await ShouldBePushedToAsync(readers);
        _received.Should().OnlyContain(n => n.Type == NotificationType.Announcement && n.Body.Contains("Pool closed"));
    }

    // The owner who also trains is on two lists.
    [Fact]
    public async Task Someone_on_two_lists_is_told_once()
    {
        _desk.GetDeskUserIdsAsync(Gym, Arg.Any<CancellationToken>()).Returns(new[] { Coach });

        await PublishAsync(AnnouncementAudiences.All);

        await ShouldBePushedToAsync(Member, Coach);
    }

    [Fact]
    public async Task Only_the_member_is_told_how_much_was_received()
    {
        await PayAsync(750m);

        await ShouldBePushedToAsync(Member);
        _received.Should().OnlyContain(n => n.Type == NotificationType.PaymentReceived && n.Body.Contains("750.00"));
    }

    [Fact]
    public async Task A_gym_with_announcements_and_money_switched_off_sends_nothing()
    {
        _flags.IsEnabledAsync(Gym, Arg.Any<string>(), Arg.Any<CancellationToken>()).Returns(false);

        await PublishAsync(AnnouncementAudiences.All);
        await PayAsync(750m);

        await ShouldBePushedToAsync();
    }

    [Fact]
    public async Task Signing_out_takes_this_phone_off_the_persons_list()
    {
        var phones = Substitute.For<IFcmTokenStore>();

        var result = await new RemoveDeviceTokenCommandHandler(phones).Handle(new(Member, "this-phone"), CancellationToken.None);

        result.IsSuccess.Should().BeTrue();
        await phones.Received(1).RemoveTokenAsync(Member, "this-phone", Arg.Any<CancellationToken>());
    }
}
