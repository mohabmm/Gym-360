using GymApp.Common.Application.FeatureFlags;
using GymApp.Modules.Billing.IntegrationEvents;
using GymApp.Modules.Communication.Application.Abstractions;
using GymApp.Modules.Communication.Application.Contracts;
using GymApp.Modules.Communication.Application.IntegrationEventHandlers;
using GymApp.Modules.Communication.Application.Notifications;
using GymApp.Modules.Communication.Domain.Repositories;
using GymApp.Modules.Identity.Shared;
using GymApp.Modules.Training.IntegrationEvents;
using Microsoft.Extensions.Logging.Abstractions;

namespace GymApp.Tests.Application.Pt;

/// <summary>pt.starter_plan: the coach hears about a new client and about unlocked programs; the tap opens the member.</summary>
public class StarterPlanNotificationTests
{
    private static readonly Guid Gym = Guid.NewGuid();
    private static readonly Guid Member = Guid.NewGuid();
    private static readonly Guid Coach = Guid.NewGuid();

    private readonly IFeatureFlagService _flags = Substitute.For<IFeatureFlagService>();
    private readonly IPushNotificationService _push = Substitute.For<IPushNotificationService>();
    private readonly StarterPlanIntegrationEventHandlers _sut;
    private readonly SessionPackageAssignedIntegrationEventHandler _opened;
    private readonly List<(Guid To, PushContent Content)> _pushed = new();

    public StarterPlanNotificationTests()
    {
        _flags.IsEnabledAsync(Gym, FeatureKeys.PtStarterPlan, Arg.Any<CancellationToken>()).Returns(true);
        var users = Substitute.For<IUserDisplayLookup>();
        users.GetDisplayNamesAsync(default!, default).ReturnsForAnyArgs(new Dictionary<Guid, UserDisplay>());
        _push.WhenForAnyArgs(p => p.SendAsync(default, default!, default))
            .Do(ci => _pushed.Add((ci.ArgAt<Guid>(0), ci.ArgAt<PushContent>(1))));

        var notifier = new PtNotifier(
            Substitute.For<INotificationRepository>(),
            Substitute.For<INotificationPreferenceRepository>(),
            new PtPushSender(_push, NullLogger<PtPushSender>.Instance),
            users,
            Substitute.For<ICommunicationUnitOfWork>());
        _sut = new StarterPlanIntegrationEventHandlers(_flags, notifier);
        _opened = new SessionPackageAssignedIntegrationEventHandler(_flags, notifier);
    }

    private static SessionPackageAssignedIntegrationEvent Assigned(bool trial) =>
        new(Guid.NewGuid(), Gym, Member, Coach, trial, "pkg", trial ? 2 : 12);

    // Neither was told: the member had just paid, and the coach found the client by scrolling his list.
    [Theory]
    [InlineData(true, "حصتين تجريبية")]
    [InlineData(false, "12 حصة")]
    public async Task Every_package_tells_the_coach_who_and_the_member_how_many_sessions_with_whom(bool trial, string sessions)
    {
        await _opened.Handle(Assigned(trial), CancellationToken.None);

        var coach = _pushed.Single(p => p.To == Coach).Content;
        coach.Title.Should().StartWith("عميل جديد معاك");
        coach.Body.Should().Contain(sessions);
        coach.Data!["route"].Should().Be($"/clients/{Member}");
        var member = _pushed.Single(p => p.To == Member).Content;
        member.Body.Should().StartWith(ArabicCount.Sessions(trial ? 2 : 12)).And.Contain("مع كابتن");
        member.Data!["route"].Should().Be("/more/membership");
    }

    [Fact]
    public async Task Someone_who_goes_on_with_the_same_coach_is_not_called_a_new_client()
    {
        await _opened.Handle(Assigned(trial: false) with { IsAlreadyTheirClient = true }, CancellationToken.None);

        _pushed.Single(p => p.To == Coach).Content.Title.Should().StartWith("باقة جديدة معاك");
    }

    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public async Task The_three_day_plan_is_the_first_step_only_where_the_gym_has_it(bool hasIt)
    {
        _flags.IsEnabledAsync(Gym, FeatureKeys.PtStarterPlan, Arg.Any<CancellationToken>()).Returns(hasIt);

        await _opened.Handle(Assigned(trial: true), CancellationToken.None);
        await _sut.Handle(new PlanProgramsUnlockedIntegrationEvent(Gym, Coach, Member, Guid.NewGuid()), CancellationToken.None);

        _pushed.Any(p => p.Content.Body.Contains("خطة 3 أيام")).Should().Be(hasIt);
        _pushed.Any(p => p.Content.Data!["type"] == StarterPlanIntegrationEventHandlers.ProgramsUnlockedType).Should().Be(hasIt);
    }

    [Fact]
    public async Task Unlocking_tells_the_coach()
    {
        await _sut.Handle(new PlanProgramsUnlockedIntegrationEvent(Gym, Coach, Member, Guid.NewGuid()), CancellationToken.None);

        _pushed.Should().ContainSingle(p => p.To == Coach
            && p.Content.Data!["type"] == StarterPlanIntegrationEventHandlers.ProgramsUnlockedType
            && p.Content.Title.Contains("أسبوع"));
    }

    [Fact]
    public async Task A_30_day_unlock_says_30_days()
    {
        await _sut.Handle(new PlanProgramsUnlockedIntegrationEvent(Gym, Coach, Member, Guid.NewGuid(), LengthDays: 30), CancellationToken.None);

        _pushed.Should().ContainSingle(p => p.Content.Title.Contains("30 يوم"));
    }
}
