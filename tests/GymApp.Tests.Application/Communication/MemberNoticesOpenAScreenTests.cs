using GymApp.Common.Application.Abstractions;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Modules.Billing.IntegrationEvents;
using GymApp.Modules.Communication.Application.Abstractions;
using GymApp.Modules.Communication.Application.Contracts;
using GymApp.Modules.Communication.Application.IntegrationEventHandlers;
using GymApp.Modules.Communication.Application.Notifications;
using GymApp.Modules.Communication.Domain.Entities;
using GymApp.Modules.Communication.Domain.Repositories;
using GymApp.Modules.Gyms.IntegrationEvents;
using GymApp.Modules.Gyms.Shared;
using GymApp.Modules.Identity.Shared;
using GymApp.Modules.Progress.IntegrationEvents;
using GymApp.Modules.Scheduling.IntegrationEvents;
using Microsoft.Extensions.Logging.Abstractions;
using Milestones = GymApp.Modules.Billing.IntegrationEvents.SessionPackageMilestoneReachedIntegrationEvent.Milestones;

namespace GymApp.Tests.Application.Communication;

/// <summary>
/// "Tap to confirm" has to open something: the member's app only opens a notice that names a
/// screen, and it did nothing when the notice about a session, a package or the trial was tapped.
/// </summary>
public class MemberNoticesOpenAScreenTests
{
    private static readonly Guid Gym = Guid.NewGuid();
    private static readonly Guid Member = Guid.NewGuid();
    private static readonly Guid Coach = Guid.NewGuid();
    private static readonly Guid Desk = Guid.NewGuid();

    private readonly IFeatureFlagService _flags = Substitute.For<IFeatureFlagService>();
    private readonly IGymDeskLookup _desk = Substitute.For<IGymDeskLookup>();
    private readonly PtNotifier _notifier;
    private readonly List<Notification> _received = new();

    public MemberNoticesOpenAScreenTests()
    {
        _flags.IsEnabledAsync(Gym, Arg.Any<string>(), Arg.Any<CancellationToken>()).Returns(true);
        _desk.GetDeskUserIdsAsync(Gym, Arg.Any<CancellationToken>()).Returns(new[] { Desk });
        var inbox = Substitute.For<INotificationRepository>();
        inbox.AddAsync(Arg.Do<Notification>(_received.Add), Arg.Any<CancellationToken>());
        var users = Substitute.For<IUserDisplayLookup>();
        users.GetDisplayNamesAsync(default!, default).ReturnsForAnyArgs(new Dictionary<Guid, UserDisplay>());
        _notifier = new PtNotifier(
            inbox,
            Substitute.For<INotificationPreferenceRepository>(),
            new PtPushSender(Substitute.For<IPushNotificationService>(), NullLogger<PtPushSender>.Instance),
            users,
            Substitute.For<ICommunicationUnitOfWork>());
    }

    private string? OpensFor(Guid person) => _received.Single(n => n.UserId == person).Data.GetValueOrDefault("route");

    private Task PackageReached(string milestone) =>
        new SessionPackageMilestoneReachedIntegrationEventHandler(_flags, _desk, _notifier).Handle(
            new(Guid.NewGuid(), Gym, Member, Coach, milestone, 1, 8, IsTrial: false), default);

    [Fact]
    public async Task A_session_to_confirm_opens_the_members_sessions_and_not_a_screen_of_the_coachs_app()
    {
        await new SessionCompletedIntegrationEventHandler(_flags, _notifier)
            .Handle(new SessionCompletedIntegrationEvent(Guid.NewGuid(), Coach, Member, Gym), default);

        OpensFor(Member).Should().Be("/schedule");
    }

    [Fact]
    public async Task A_session_the_desk_took_back_is_told_to_the_member_who_objected_and_to_the_coach()
    {
        await new SessionReversedIntegrationEventHandler(_flags, _notifier)
            .Handle(new SessionReversedIntegrationEvent(Guid.NewGuid(), Coach, Member, Gym), default);

        _received.Single(n => n.UserId == Member).Body.Should().Contain("مش محسوبة من باقتك");
        _received.Single(n => n.UserId == Coach).Body.Should().Contain("مش محسوبة");
        OpensFor(Member).Should().Be("/schedule");
        OpensFor(Coach).Should().BeNull();
    }

    // Recorded for the wrong client or the wrong day: he hears which day it was and who corrected it.
    [Fact]
    public async Task A_session_the_desk_took_back_by_itself_says_the_day_and_who_and_tells_the_coach_why()
    {
        await new SessionReversedIntegrationEventHandler(_flags, _notifier)
            .Handle(new SessionReversedIntegrationEvent(Guid.NewGuid(), Coach, Member, Gym,
                new SessionTakenBack(ByCoach: false, new DateOnly(2026, 12, 27), "العميل كان مسافر")), default);

        _received.Single(n => n.UserId == Member).Body.Should()
            .Contain("الأحد 27 ديسمبر").And.Contain("مش محسوبة من باقتك").And.Contain("الاستقبال").And.NotContain("مسافر");
        _received.Single(n => n.UserId == Coach).Body.Should().Contain("الأحد 27 ديسمبر").And.Contain("العميل كان مسافر");
        OpensFor(Member).Should().Be("/schedule");
    }

    [Fact]
    public async Task A_session_the_coach_undid_is_told_to_the_member_and_not_to_himself()
    {
        await new SessionReversedIntegrationEventHandler(_flags, _notifier)
            .Handle(new SessionReversedIntegrationEvent(Guid.NewGuid(), Coach, Member, Gym,
                new SessionTakenBack(ByCoach: true, new DateOnly(2026, 12, 27), null)), default);

        _received.Should().ContainSingle().Which.UserId.Should().Be(Member);
        _received[0].Body.Should().Contain("الأحد 27 ديسمبر").And.Contain("التعديل من كابتن");
    }

    // The member objected, the desk checked and kept the session: he only saw his objection disappear.
    [Fact]
    public async Task A_session_the_desk_kept_is_explained_to_the_member_and_the_coach_hears_how_it_ended()
    {
        var session = Guid.NewGuid();

        await new SessionDisputeRejectedIntegrationEventHandler(_flags, _notifier)
            .Handle(new SessionDisputeRejectedIntegrationEvent(session, Coach, Member, Gym), default);

        _received.Single(n => n.UserId == Member).Body.Should().Contain("اتأكد إنها تمت").And.Contain("الاستقبال موجود");
        _received.Single(n => n.UserId == Coach).Body.Should().Contain("اتأكد إنها تمت").And.Contain("محسوبة");
        OpensFor(Coach).Should().BeNull("his app finds the client by the member's id");
        OpensFor(Member).Should().Be($"/schedule/sessions/{session}");
    }

    [Theory]
    [InlineData(Milestones.RenewalThreeLeft, "/more/membership")]
    [InlineData(Milestones.RenewalOneLeft, "/more/membership")]
    [InlineData(Milestones.PackageFinished, "/more/membership")]
    [InlineData(Milestones.TrialFinished, "/progress/trial-complete")]
    [InlineData(Milestones.TrialFollowUpDay3, "/progress/trial-complete")]
    [InlineData(Milestones.TrialLastChanceDay12, "/progress/trial-complete")]
    public async Task A_package_or_trial_running_out_opens_where_the_member_can_ask_for_the_next_one(string milestone, string screen)
    {
        await PackageReached(milestone);

        OpensFor(Member).Should().Be(screen);
        _received.Should().NotContain(n => n.UserId != Member && n.Data.ContainsKey("route"));
    }

    [Fact]
    public async Task The_coachs_plan_after_the_trial_opens_that_plan()
    {
        await new TrialRecapSentIntegrationEventHandler(_flags, _notifier)
            .Handle(new TrialRecapSentIntegrationEvent(Guid.NewGuid(), Gym, Member, Coach, 12), default);

        OpensFor(Member).Should().Be("/progress/trial-complete");
    }

    [Fact]
    public async Task Money_received_opens_the_payments()
    {
        await new PaymentReceivedIntegrationEventHandler(_flags, _notifier)
            .Handle(new PaymentReceivedIntegrationEvent(Guid.NewGuid(), Gym, Member, 900), default);

        OpensFor(Member).Should().Be("/more/membership");
    }

    [Fact]
    public async Task Gym_news_opens_the_announcements()
    {
        var members = Substitute.For<IGymMembershipChecker>();
        members.GetMemberIdsAsync(Gym, Arg.Any<CancellationToken>()).Returns(new[] { Member });

        await new AnnouncementPublishedIntegrationEventHandler(_flags, members, _desk, _notifier)
            .Handle(new AnnouncementPublishedIntegrationEvent(Gym, Guid.NewGuid(), "Pool closed", AnnouncementAudiences.Members), default);

        OpensFor(Member).Should().Be("/more/announcements");
    }

    [Fact]
    public async Task A_run_of_days_opens_the_members_progress()
    {
        await new StreakMilestoneReachedIntegrationEventHandler(_flags, _notifier)
            .Handle(new StreakMilestoneReachedIntegrationEvent(Member, Gym, "Workout", 7), default);

        OpensFor(Member).Should().Be("/progress");
    }

    private Task PackageCancelled(SessionsCancelled sessions) =>
        new SessionPackageCancelledIntegrationEventHandler(_flags, _notifier)
            .Handle(new SessionPackageCancelledIntegrationEvent(Guid.NewGuid(), Gym, Member, Coach, sessions), default);

    // D-21: the rest of a package sold by mistake is cancelled; one notice each, with the numbers.
    [Fact]
    public async Task What_was_left_of_a_package_is_cancelled_and_the_member_and_the_coach_are_told_once_with_the_numbers()
    {
        await PackageCancelled(new SessionsCancelled(Cancelled: 7, Taken: 3, GivenBack: 1400m));

        _received.Single(n => n.UserId == Member).Body.Should().Contain("7 حصص").And.Contain("(3)").And.Contain("1,400");
        _received.Single(n => n.UserId == Coach).Body.Should().Contain("7 حصص").And.NotContain("1,400", "the money is between the desk and the member");
        OpensFor(Member).Should().Be("/more/membership");
    }

    [Fact]
    public async Task A_package_cancelled_untouched_with_nothing_given_back_speaks_of_neither()
    {
        await PackageCancelled(new SessionsCancelled(Cancelled: 10, Taken: 0, GivenBack: 0m));

        _received.Single(n => n.UserId == Member).Body.Should().NotContain("محسوبة").And.NotContain("جنيه");
        _received.Single(n => n.UserId == Coach).Body.Should().NotContain("محسوبة");
    }
}
