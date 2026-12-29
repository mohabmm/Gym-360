using GymApp.Common.Application.Abstractions;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Modules.Billing.IntegrationEvents;
using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Communication.Application.Abstractions;
using GymApp.Modules.Communication.Application.Commands.MarkMessagesRead;
using GymApp.Modules.Communication.Application.Commands.MarkNotificationRead;
using GymApp.Modules.Communication.Application.Contracts;
using GymApp.Modules.Communication.Application.DomainEventHandlers;
using GymApp.Modules.Communication.Application.IntegrationEventHandlers;
using GymApp.Modules.Communication.Application.Notifications;
using GymApp.Modules.Communication.Domain.Entities;
using GymApp.Modules.Communication.Domain.Enums;
using GymApp.Modules.Communication.Domain.Events;
using GymApp.Modules.Communication.Domain.Repositories;
using GymApp.Modules.Gyms.IntegrationEvents;
using GymApp.Modules.Gyms.Shared;
using GymApp.Modules.Identity.IntegrationEvents;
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
        _received.Single(n => n.UserId == Coach).Body.Should()
            .NotContain("المراجعة", "the coach has no such list").And.Contain("الاستقبال هيراجعها");
    }

    [Fact]
    public async Task An_objection_taken_back_is_told_to_everyone_who_heard_of_it()
    {
        await new SessionDisputedIntegrationEventHandler(_flags, _desk, _notifier)
            .Handle(new SessionDisputeTakenBackIntegrationEvent(Guid.NewGuid(), Coach, Member, Gym), CancellationToken.None);

        ToldInOrder.Should().BeEquivalentTo(new[] { Desk, Coach });
        _received.Should().OnlyContain(n => n.Body.Contains("Ahmed Ali") && n.Body.Contains("اتأكدت"));
        _received.Should().NotContain(n => n.Data["type"] == "session_disputed", "there is nothing left to review");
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
                .Handle(new SessionDisputedIntegrationEvent(Guid.NewGuid(), Coach, Member, Gym), default),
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
    public async Task A_logged_session_is_told_to_the_member_and_not_to_the_coach_who_logged_it(bool memberConfirms, NotificationType memberNotice)
    {
        if (!memberConfirms) SwitchedOff(FeatureKeys.PtDualSessionLogging);
        var handler = new SessionCompletedIntegrationEventHandler(_flags, _notifier);

        await handler.Handle(new SessionCompletedIntegrationEvent(Guid.NewGuid(), Coach, Member, Gym), CancellationToken.None);

        // C-25: 20 of the 26 on his bell were his own sessions, and he stopped looking.
        _received.Select(n => (n.UserId, n.Type)).Should().Equal((Member, memberNotice));
        _received.Single(n => n.UserId == Member).Data.Values.Contains("session_confirm").Should().Be(memberConfirms, "the tap opens the confirm screen");
        await _push.ReceivedWithAnyArgs(memberConfirms ? 1 : 0).SendAsync(default, default!, default);
        await _unitOfWork.Received().SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    private Task NoticeAsync(NotificationDelivery delivery = NotificationDelivery.ListAndPhone) =>
        _notifier.SendAsync(
            new PtNotification(Gym, new[] { Member }, NotificationType.Announcement, NotificationTexts.Announcement("Pool closed"), new())
            {
                Delivery = delivery,
            },
            CancellationToken.None);

    // The switch "Messages" was on both apps' settings pages, yet a message never rang any phone.
    [Theory]
    [InlineData(true, 1)]
    [InlineData(false, 0)]
    public async Task A_chat_message_rings_the_other_persons_phone_and_keeps_its_words_private(bool chatIsOn, int rung)
    {
        if (!chatIsOn) SwitchedOff(FeatureKeys.CommunicationChat);

        await new MessageSentDomainEventHandler(_flags, _notifier)
            .Handle(new MessageSentDomainEvent(Gym, Guid.NewGuid(), Coach, Member), CancellationToken.None);

        await ShouldReachAsync(new(Kept: 0, rung));
        await _push.Received(rung).SendAsync(
            Member, Arg.Is<PushContent>(p => p.Body.Contains("Bassem") && p.Data!["route"] == "/more/chat"), Arg.Any<CancellationToken>());
    }

    /// <summary>What a person switched on for one kind of notice.</summary>
    public sealed record Switches(bool Push, bool InApp);

    /// <summary>How often a notice was kept in the list, and how often the phone rang.</summary>
    public sealed record Reached(int Kept, int Rung);

    private NotificationPreference MemberChose(Switches chosen)
    {
        var preference = NotificationPreference.Create(Member, Gym);
        preference.SetPreference(NotificationType.Announcement, chosen.Push, chosen.InApp);
        _preferences.GetByUserAsync(Member, Gym, Arg.Any<CancellationToken>()).Returns(preference);
        return preference;
    }

    private async Task ShouldReachAsync(Reached expected)
    {
        _received.Should().HaveCount(expected.Kept);
        await _push.ReceivedWithAnyArgs(expected.Rung).SendAsync(default, default!, default);
    }

    public static TheoryData<Switches, Reached> EverySwitch => new()
    {
        { new(Push: true, InApp: true), new(Kept: 1, Rung: 1) },
        { new(Push: false, InApp: true), new(Kept: 1, Rung: 0) },
        { new(Push: true, InApp: false), new(Kept: 0, Rung: 1) },
        { new(Push: false, InApp: false), new(Kept: 0, Rung: 0) },
    };

    [Theory]
    [MemberData(nameof(EverySwitch))]
    public async Task A_notice_follows_the_persons_switches(Switches chosen, Reached expected)
    {
        MemberChose(chosen);

        await NoticeAsync();

        await ShouldReachAsync(expected);
    }

    // With "offers" off, a member never read that somebody gave them a new password.
    [Fact]
    public async Task A_notice_about_the_persons_own_account_has_no_switch()
    {
        var preference = NotificationPreference.Create(Member, Gym);
        foreach (var type in Enum.GetValues<NotificationType>())
            preference.SetPreference(type, pushEnabled: false, inAppEnabled: false);
        _preferences.GetByUserAsync(Member, Gym, Arg.Any<CancellationToken>()).Returns(preference);

        await new FirstPasswordGivenIntegrationEventHandler(_notifier)
            .Handle(new FirstPasswordGivenIntegrationEvent(Member, Gym, DateTime.UtcNow), CancellationToken.None);

        _received.Should().ContainSingle(n => n.UserId == Member);
    }

    [Fact]
    public async Task A_notice_goes_only_where_it_belongs()
    {
        await NoticeAsync(NotificationDelivery.ListOnly);
        await ShouldReachAsync(new(Kept: 1, Rung: 0));

        await NoticeAsync(NotificationDelivery.PhoneOnly);
        await ShouldReachAsync(new(Kept: 1, Rung: 1));
    }

    // Quiet hours are the clock on the wall in Egypt; they were compared with UTC, two or three hours behind.
    [Theory]
    [InlineData(-3, 3, 0)]
    [InlineData(4, 6, 1)]
    public async Task A_phone_stays_silent_in_quiet_hours_and_the_notice_waits_in_the_list(int fromHours, int toHours, int rung)
    {
        var cairoNow = TimeOnly.FromDateTime(TimeZoneInfo.ConvertTimeFromUtc(DateTime.UtcNow, TimeZoneInfo.FindSystemTimeZoneById("Africa/Cairo")));
        MemberChose(new(Push: true, InApp: true)).SetQuietHours(cairoNow.AddHours(fromHours), cairoNow.AddHours(toHours));

        await NoticeAsync();

        await ShouldReachAsync(new(Kept: 1, rung));
    }

    [Fact]
    public async Task Nobody_marks_someone_elses_notification_as_read()
    {
        await NoticeAsync();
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

    // 1,050 pounds of sessions went with the account, and neither the desk nor the coach heard of it.
    [Fact]
    public async Task An_account_deleted_with_sessions_left_is_told_to_the_desk_with_the_number_and_to_the_coach()
    {
        var left = Substitute.For<ISessionsLeftLookup>();
        left.GetAsync(Gym, Member, Arg.Any<CancellationToken>()).Returns(new[] { new SessionsLeft(Coach, 3, IsTrial: false) });

        await new MemberDeletedAccountIntegrationEventHandler(left, _desk, _notifier)
            .Handle(new MemberDeletedAccountIntegrationEvent(Gym, Member) { StaysOnTheList = true }, default);

        ToldInOrder.Should().Equal(Desk, Coach);
        _received.Should().OnlyContain(n => n.Title.Contains("Ahmed Ali"));
        _received[0].Body.Should().Contain("3 حصص مع كابتن Bassem");
        _received.Should().OnlyContain(n => n.Data!["memberId"] == Member.ToString(), "their page is still there to open");
    }

    [Theory]
    [InlineData(true, "فلوس ما اتدفعتش")]
    [InlineData(false, "مفيش حصص باقية")]
    public async Task An_account_deleted_with_no_sessions_left_says_whether_money_is_owed(bool owes, string says)
    {
        await new MemberDeletedAccountIntegrationEventHandler(Substitute.For<ISessionsLeftLookup>(), _desk, _notifier)
            .Handle(new MemberDeletedAccountIntegrationEvent(Gym, Member) { StaysOnTheList = owes }, default);

        ToldInOrder.Should().Equal(Desk);
        _received[0].Body.Should().Contain(says);
        _received[0].Data!.ContainsKey("memberId").Should().Be(owes, "a page opens only for someone still on the list");
    }
}
