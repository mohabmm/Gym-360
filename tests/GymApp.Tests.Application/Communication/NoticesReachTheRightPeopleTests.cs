using GymApp.Common.Application.Abstractions;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Modules.Billing.IntegrationEvents;
using GymApp.Modules.Communication.Application.Abstractions;
using GymApp.Modules.Communication.Application.Commands.CreateNotification;
using GymApp.Modules.Communication.Application.Commands.MarkMessagesRead;
using GymApp.Modules.Communication.Application.Commands.MarkNotificationRead;
using GymApp.Modules.Communication.Application.Contracts;
using GymApp.Modules.Communication.Application.IntegrationEventHandlers;
using GymApp.Modules.Communication.Application.Notifications;
using GymApp.Modules.Communication.Domain.Entities;
using GymApp.Modules.Communication.Domain.Enums;
using GymApp.Modules.Communication.Domain.Repositories;
using GymApp.Modules.Gyms.Shared;
using GymApp.Modules.Identity.Shared;
using GymApp.Modules.Scheduling.IntegrationEvents;
using Microsoft.Extensions.Logging.Abstractions;

namespace GymApp.Tests.Application.Communication;

/// <summary>
/// A notice names a member's sessions or money, so it goes only to the people it is for: the member,
/// their own coach, and the desk when the desk has something to do.
/// </summary>
public class NoticesReachTheRightPeopleTests
{
    private static readonly Guid Gym = Guid.NewGuid();
    private static readonly Guid Member = Guid.NewGuid();
    private static readonly Guid Coach = Guid.NewGuid();
    private static readonly Guid Desk = Guid.NewGuid();

    private readonly IFeatureFlagService _flags = Substitute.For<IFeatureFlagService>();
    private readonly INotificationRepository _inbox = Substitute.For<INotificationRepository>();
    private readonly INotificationPreferenceRepository _preferences = Substitute.For<INotificationPreferenceRepository>();
    private readonly IPushNotificationService _push = Substitute.For<IPushNotificationService>();
    private readonly IGymDeskLookup _desk = Substitute.For<IGymDeskLookup>();
    private readonly ICommunicationUnitOfWork _unitOfWork = Substitute.For<ICommunicationUnitOfWork>();
    private readonly PtNotifier _notifier;
    private readonly List<Notification> _received = new();

    public NoticesReachTheRightPeopleTests()
    {
        _flags.IsEnabledAsync(Gym, Arg.Any<string>(), Arg.Any<CancellationToken>()).Returns(true);
        _desk.GetDeskUserIdsAsync(Gym, Arg.Any<CancellationToken>()).Returns(new[] { Desk });
        _inbox.AddAsync(Arg.Do<Notification>(_received.Add), Arg.Any<CancellationToken>());
        var users = Substitute.For<IUserDisplayLookup>();
        users.GetDisplayNamesAsync(default!, default).ReturnsForAnyArgs(new Dictionary<Guid, UserDisplay>
        {
            [Member] = new(Member, "Ahmed Ali", null),
            [Coach] = new(Coach, "Bassem", null),
        });
        _notifier = new PtNotifier(_inbox, _preferences, new PtPushSender(_push, NullLogger<PtPushSender>.Instance), users, _unitOfWork);
    }

    private IEnumerable<Guid> ToldInOrder => _received.Select(n => n.UserId);

    private void SwitchedOff(string flag) => _flags.IsEnabledAsync(Gym, flag, Arg.Any<CancellationToken>()).Returns(false);

    [Fact]
    public async Task A_disputed_session_goes_to_the_desk_and_the_coach_with_the_members_name()
    {
        var handler = new SessionDisputedIntegrationEventHandler(_flags, _desk, _notifier);

        await handler.Handle(new SessionDisputedIntegrationEvent(Guid.NewGuid(), Coach, Member, Gym), CancellationToken.None);

        ToldInOrder.Should().BeEquivalentTo(new[] { Desk, Coach });
        _received.Should().OnlyContain(n => n.Body.Contains("Ahmed Ali") && n.Type == NotificationType.SessionDisputed);
        _received.Should().OnlyContain(n => n.Data["type"] == "session_disputed", "the tap opens the review list");
    }

    [Fact]
    public async Task An_interested_member_is_passed_to_the_desk_and_the_coach_with_the_package_they_picked()
    {
        var handler = new PackageInterestCreatedIntegrationEventHandler(_flags, _desk, _notifier);
        var lead = new PackageInterestCreatedIntegrationEvent(Guid.NewGuid(), Gym, Member, Coach, "Renewal", 8, 16, "16 Sessions");

        await handler.Handle(lead, CancellationToken.None);

        ToldInOrder.Should().BeEquivalentTo(new[] { Desk, Coach });
        _received.Should().OnlyContain(n => n.Body.Contains("16 Sessions"));
    }

    [Fact]
    public async Task The_coachs_plan_after_a_trial_goes_to_the_member_only()
    {
        var handler = new TrialRecapSentIntegrationEventHandler(_flags, _notifier);

        await handler.Handle(new TrialRecapSentIntegrationEvent(Guid.NewGuid(), Gym, Member, Coach, 12), CancellationToken.None);

        ToldInOrder.Should().Equal(Member);
        _received[0].Body.Should().Contain("Bassem");
    }

    [Theory]
    [InlineData(FeatureKeys.PtDualSessionLogging)]
    [InlineData(FeatureKeys.PtPackageInterest)]
    [InlineData(FeatureKeys.PtTrialRecap)]
    public async Task A_feature_that_is_off_sends_nothing(string flag)
    {
        SwitchedOff(flag);

        await (flag switch
        {
            FeatureKeys.PtDualSessionLogging => new SessionDisputedIntegrationEventHandler(_flags, _desk, _notifier)
                .Handle(new(Guid.NewGuid(), Coach, Member, Gym), default),
            FeatureKeys.PtPackageInterest => new PackageInterestCreatedIntegrationEventHandler(_flags, _desk, _notifier)
                .Handle(new(Guid.NewGuid(), Gym, Member, Coach, "Renewal", 8), default),
            _ => new TrialRecapSentIntegrationEventHandler(_flags, _notifier)
                .Handle(new(Guid.NewGuid(), Gym, Member, Coach, 12), default),
        });

        _received.Should().BeEmpty();
    }

    // With "both sides confirm" on, the member is asked to confirm; without it they are only told.
    [Theory]
    [InlineData(true, NotificationType.SessionConfirmation)]
    [InlineData(false, NotificationType.SessionReminder)]
    public async Task A_logged_session_is_told_to_the_coach_and_to_the_member(bool memberConfirms, NotificationType memberNotice)
    {
        if (!memberConfirms) SwitchedOff(FeatureKeys.PtDualSessionLogging);
        var handler = new SessionCompletedIntegrationEventHandler(_inbox, _unitOfWork, _flags, _notifier);

        await handler.Handle(new SessionCompletedIntegrationEvent(Guid.NewGuid(), Coach, Member, Gym), CancellationToken.None);

        _received.Select(n => (n.UserId, n.Type)).Should().BeEquivalentTo(new[]
        {
            (Coach, NotificationType.TrainerFeedback), (Member, memberNotice),
        });
        _received.Single(n => n.UserId == Member).Data.Values.Contains("session_confirm").Should().Be(memberConfirms, "the tap opens the confirm screen");
        await _unitOfWork.Received().SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    private Task CreateAsync() =>
        new CreateNotificationCommandHandler(_inbox, _preferences, _push, _unitOfWork)
            .Handle(new CreateNotificationCommand(Member, Gym, "Hi", "There", "Message", null), CancellationToken.None);

    [Theory]
    [InlineData(true, true, 1, 1)]
    [InlineData(false, true, 1, 0)]
    [InlineData(false, false, 0, 0)]
    public async Task A_single_notice_follows_the_persons_switches(bool push, bool inApp, int kept, int pushed)
    {
        var preference = NotificationPreference.Create(Member, Gym);
        preference.SetPreference(NotificationType.Message, push, inApp);
        _preferences.GetByUserAsync(Member, Gym, Arg.Any<CancellationToken>()).Returns(preference);

        await CreateAsync();

        _received.Should().HaveCount(kept);
        await _push.ReceivedWithAnyArgs(pushed).SendAsync(default, default!, default);
        _received.Count(n => n.IsPushSent).Should().Be(pushed);
        await _unitOfWork.Received(kept).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Someone_who_never_opened_the_settings_gets_the_push()
    {
        await CreateAsync();

        await _push.Received(1).SendAsync(Member, Arg.Any<PushContent>(), Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Nobody_marks_someone_elses_notification_as_read()
    {
        await CreateAsync();
        var notification = _received.Single();
        _inbox.GetByIdAsync(notification.Id, Arg.Any<CancellationToken>()).Returns(notification);
        var handler = new MarkNotificationReadCommandHandler(_inbox, _unitOfWork);

        (await handler.Handle(new MarkNotificationReadCommand(notification.Id, Coach), default)).IsFailure.Should().BeTrue();
        notification.IsRead.Should().BeFalse();

        (await handler.Handle(new MarkNotificationReadCommand(notification.Id, Member), default)).IsSuccess.Should().BeTrue();
        notification.IsRead.Should().BeTrue();
        await _unitOfWork.Received(2).SaveChangesAsync(Arg.Any<CancellationToken>()); // created, then read
    }

    [Fact]
    public async Task Opening_a_chat_marks_the_other_persons_messages_read_and_tells_them()
    {
        var chat = Conversation.Create(Gym, ConversationType.Direct, new List<Guid> { Member, Coach });
        chat.SendMessage(Coach, "See you at 7");
        chat.SendMessage(Member, "Ok");
        var chats = Substitute.For<IConversationRepository>();
        chats.GetByIdAsync(chat.Id, Arg.Any<CancellationToken>()).Returns(chat);
        var live = Substitute.For<IChatNotifier>();
        var handler = new MarkMessagesReadCommandHandler(chats, _unitOfWork, live);

        (await handler.Handle(new MarkMessagesReadCommand(chat.Id, Desk), default)).IsFailure.Should().BeTrue("the desk is not in this chat");
        await handler.Handle(new MarkMessagesReadCommand(chat.Id, Member), default);

        chat.Messages.Select(m => (m.SenderId, m.IsRead)).Should().Equal((Coach, true), (Member, false));
        await live.Received(1).NotifyMessagesReadAsync(chat.Id, Member, Arg.Any<DateTime>(), Arg.Any<CancellationToken>());
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }
}
