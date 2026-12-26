using GymApp.Common.Application.FeatureFlags;
using GymApp.Modules.Billing.IntegrationEvents;
using GymApp.Modules.Communication.Application.Abstractions;
using GymApp.Modules.Communication.Application.Contracts;
using GymApp.Modules.Communication.Application.IntegrationEventHandlers;
using GymApp.Modules.Communication.Application.Notifications;
using GymApp.Modules.Communication.Domain.Entities;
using GymApp.Modules.Communication.Domain.Enums;
using GymApp.Modules.Communication.Domain.Repositories;
using GymApp.Modules.Gyms.Shared;
using GymApp.Modules.Identity.Shared;
using Microsoft.Extensions.Logging.Abstractions;
using Milestones = GymApp.Modules.Billing.IntegrationEvents.SessionPackageMilestoneReachedIntegrationEvent.Milestones;

namespace GymApp.Tests.Application.Pt;

/// <summary>Who hears about 3/1 renewal reminders and trial alerts, and that flags switch them off.</summary>
public class PtReminderRecipientsTests
{
    private static readonly Guid Gym = Guid.NewGuid();
    private static readonly Guid Member = Guid.NewGuid();
    private static readonly Guid Coach = Guid.NewGuid();
    private static readonly Guid Desk = Guid.NewGuid();

    private readonly IFeatureFlagService _flags = Substitute.For<IFeatureFlagService>();
    private readonly IPushNotificationService _push = Substitute.For<IPushNotificationService>();
    private readonly INotificationRepository _inbox = Substitute.For<INotificationRepository>();
    private readonly INotificationPreferenceRepository _preferences = Substitute.For<INotificationPreferenceRepository>();
    private readonly ICommunicationUnitOfWork _unitOfWork = Substitute.For<ICommunicationUnitOfWork>();
    private readonly SessionPackageMilestoneReachedIntegrationEventHandler _sut;

    public PtReminderRecipientsTests()
    {
        _flags.IsEnabledAsync(Gym, Arg.Any<string>(), Arg.Any<CancellationToken>()).Returns(true);
        var desk = Substitute.For<IGymDeskLookup>();
        desk.GetDeskUserIdsAsync(Gym, Arg.Any<CancellationToken>()).Returns(new[] { Desk });
        var users = Substitute.For<IUserDisplayLookup>();
        users.GetDisplayNamesAsync(default!, default).ReturnsForAnyArgs(new Dictionary<Guid, UserDisplay>());

        var notifier = new PtNotifier(
            _inbox,
            _preferences,
            new PtPushSender(_push, NullLogger<PtPushSender>.Instance),
            users,
            _unitOfWork);

        _sut = new SessionPackageMilestoneReachedIntegrationEventHandler(_flags, desk, notifier);
    }

    private static SessionPackageMilestoneReachedIntegrationEvent Event(string milestone, int remaining, bool trial = false) =>
        new(Guid.NewGuid(), Gym, Member, Coach, milestone, remaining, 8, trial);

    private async Task<HashSet<Guid>> PushedToAsync(SessionPackageMilestoneReachedIntegrationEvent e)
    {
        var pushed = new HashSet<Guid>();
        await _push.SendAsync(Arg.Do<Guid>(id => pushed.Add(id)), Arg.Any<PushContent>(), Arg.Any<CancellationToken>());
        await _sut.Handle(e, CancellationToken.None);
        return pushed;
    }

    /// <summary>What each person finds in the app's notification list, saved.</summary>
    private async Task<Dictionary<Guid, string>> TitlesInTheInboxAsync(SessionPackageMilestoneReachedIntegrationEvent e)
    {
        var titles = new Dictionary<Guid, string>();
        await _inbox.AddAsync(Arg.Do<Notification>(n => titles.Add(n.UserId, n.Title)), Arg.Any<CancellationToken>());
        await _sut.Handle(e, CancellationToken.None);
        await _unitOfWork.Received().SaveChangesAsync(Arg.Any<CancellationToken>());
        return titles;
    }

    private void MemberSwitched(bool push, bool inApp)
    {
        var preference = NotificationPreference.Create(Member, Gym);
        preference.SetPreference(NotificationType.PackageLow, push, inApp);
        _preferences.GetByUserAsync(Member, Gym, Arg.Any<CancellationToken>()).Returns(preference);
    }

    // The push can be missed, so everyone told also finds it in the app, worded for them.
    [Theory]
    [InlineData(Milestones.RenewalThreeLeft, 3, "تبقت 3 حصص")]
    [InlineData(Milestones.RenewalOneLeft, 1, "تبقت حصة واحدة")]
    public async Task The_renewal_reminder_is_kept_in_the_app_and_says_how_many_are_left(string milestone, int left, string title)
    {
        var titles = await TitlesInTheInboxAsync(Event(milestone, left));

        (titles[Member], titles[Coach]).Should().Be((title, "تذكير بالتجديد"));
    }

    // Before the last free session it is time to offer a package; after it, the offer is late.
    [Theory]
    [InlineData(Milestones.TrialLastSession, 1, "آخر حصة تجريبية")]
    [InlineData(Milestones.TrialFinished, 0, "انتهت الحصص التجريبية")]
    public async Task The_desk_and_coach_are_told_which_moment_of_the_trial_it_is(string milestone, int left, string title)
    {
        var titles = await TitlesInTheInboxAsync(Event(milestone, left, trial: true));

        (titles[Desk], titles[Coach]).Should().Be((title, title));
    }

    [Theory]
    [InlineData(false, true, false, true)]
    [InlineData(false, false, false, false)]
    [InlineData(true, true, true, true)]
    public async Task A_member_who_switched_the_reminder_off_is_left_alone(bool push, bool inApp, bool pushed, bool kept)
    {
        MemberSwitched(push, inApp);

        var pushedTo = await PushedToAsync(Event(Milestones.RenewalThreeLeft, 3));

        pushedTo.Contains(Member).Should().Be(pushed);
        await _inbox.Received(kept ? 1 : 0).AddAsync(Arg.Is<Notification>(n => n.UserId == Member), Arg.Any<CancellationToken>());
        pushedTo.Should().Contain(Coach, "the coach's own switch is still on");
    }

    // One phone that cannot be reached must not keep the rest from hearing.
    [Fact]
    public async Task A_push_that_fails_for_the_member_still_reaches_the_coach()
    {
        _push.SendAsync(Member, Arg.Any<PushContent>(), Arg.Any<CancellationToken>()).Returns(Task.FromException(new Exception("no device")));

        await _sut.Handle(Event(Milestones.RenewalThreeLeft, 3), CancellationToken.None);

        await _push.Received(1).SendAsync(Coach, Arg.Any<PushContent>(), Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Three_left_reaches_trainee_and_coach()
    {
        (await PushedToAsync(Event(Milestones.RenewalThreeLeft, 3))).Should().BeEquivalentTo(new[] { Member, Coach });
    }

    [Fact]
    public async Task One_left_also_reaches_the_desk()
    {
        (await PushedToAsync(Event(Milestones.RenewalOneLeft, 1))).Should().BeEquivalentTo(new[] { Member, Coach, Desk });
    }

    [Fact]
    public async Task Last_free_session_reaches_coach_and_desk()
    {
        (await PushedToAsync(Event(Milestones.TrialLastSession, 1, trial: true))).Should().BeEquivalentTo(new[] { Coach, Desk });
    }

    [Fact]
    public async Task Trial_finished_reaches_coach_desk_and_trainee()
    {
        (await PushedToAsync(Event(Milestones.TrialFinished, 0, trial: true))).Should().BeEquivalentTo(new[] { Coach, Desk, Member });
    }

    [Fact]
    public async Task Trial_finished_skips_the_trainee_when_follow_ups_are_off()
    {
        _flags.IsEnabledAsync(Gym, FeatureKeys.PtTrialFollowUps, Arg.Any<CancellationToken>()).Returns(false);

        (await PushedToAsync(Event(Milestones.TrialFinished, 0, trial: true))).Should().BeEquivalentTo(new[] { Coach, Desk });
    }

    [Theory]
    [InlineData(Milestones.TrialFollowUpDay3)]
    [InlineData(Milestones.TrialLastChanceDay12)]
    public async Task Follow_up_reminders_reach_only_the_trainee(string milestone)
    {
        (await PushedToAsync(Event(milestone, 0, trial: true))).Should().BeEquivalentTo(new[] { Member });
    }

    [Theory]
    [InlineData(Milestones.TrialFollowUpDay3)]
    [InlineData(Milestones.TrialLastChanceDay12)]
    public async Task Follow_up_reminders_flag_off_sends_nothing(string milestone)
    {
        _flags.IsEnabledAsync(Gym, FeatureKeys.PtTrialFollowUps, Arg.Any<CancellationToken>()).Returns(false);

        (await PushedToAsync(Event(milestone, 0, trial: true))).Should().BeEmpty();
    }

    [Fact]
    public async Task Renewal_reminders_flag_off_sends_nothing()
    {
        _flags.IsEnabledAsync(Gym, FeatureKeys.PtRenewalReminders, Arg.Any<CancellationToken>()).Returns(false);

        (await PushedToAsync(Event(Milestones.RenewalOneLeft, 1))).Should().BeEmpty();
    }

    [Fact]
    public async Task Trial_alerts_and_follow_ups_off_sends_nothing()
    {
        _flags.IsEnabledAsync(Gym, FeatureKeys.PtTrialEndAlerts, Arg.Any<CancellationToken>()).Returns(false);
        _flags.IsEnabledAsync(Gym, FeatureKeys.PtTrialFollowUps, Arg.Any<CancellationToken>()).Returns(false);

        (await PushedToAsync(Event(Milestones.TrialFinished, 0, trial: true))).Should().BeEmpty();
    }
}
