using GymApp.Common.Application.Messaging;
using GymApp.Common.Application.Time;
using GymApp.Modules.Billing.Application.Abstractions;
using GymApp.Modules.Billing.Application.IntegrationEvents;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Billing.Domain.ValueObjects;
using GymApp.Modules.Billing.IntegrationEvents;
using GymApp.Modules.Scheduling.IntegrationEvents;

namespace GymApp.Tests.Application.Billing;

/// <summary>
/// A completed session takes one session off the member's package and pays the coach, once. The
/// "completed" event can be delivered again; the per-package guard let a re-run deduct from the
/// member's next package once the first was used up, and pay the coach again after a reversal.
/// </summary>
public class SessionCompletedIntegrationEventHandlerTests
{
    private static readonly Guid Gym = Guid.NewGuid();
    private static readonly Guid Coach = Guid.NewGuid();
    private static readonly Guid Member = Guid.NewGuid();
    private static readonly Guid SessionId = Guid.NewGuid();

    private readonly ISessionPackageRepository _packages = Substitute.For<ISessionPackageRepository>();
    private readonly ITrainerEarningsRepository _earnings = Substitute.For<ITrainerEarningsRepository>();
    private readonly IBillingUnitOfWork _unitOfWork = Substitute.For<IBillingUnitOfWork>();
    private readonly IIntegrationEventPublisher _events = Substitute.For<IIntegrationEventPublisher>();

    public SessionCompletedIntegrationEventHandlerTests() =>
        _earnings.GetTrainerRateAsync(Gym, Coach, Arg.Any<CancellationToken>()).Returns(150m);

    private Task CompleteAsync(DateOnly? trainedOn = null) =>
        new SessionCompletedIntegrationEventHandler(_packages, _earnings, _unitOfWork, _events)
            .Handle(new SessionCompletedIntegrationEvent(SessionId, Coach, Member, Gym, TrainedOn: trainedOn), CancellationToken.None);

    private static SessionPackage Package(int sessions, decimal perSession = 500m, bool isTrial = false) =>
        SessionPackage.Create(new SessionPackageDetails
        {
            GymId = Gym,
            TrainerId = Coach,
            MemberId = Member,
            TemplateId = Guid.Empty,
            Name = $"Custom: {sessions} sessions",
            TotalSessions = sessions,
            PricePerSession = Money.Create(perSession),
            TotalPrice = Money.Create(perSession * sessions),
            IsTrial = isTrial,
            AssignedBy = Guid.NewGuid(),
        });

    /// <summary>The package the member's next session comes off.</summary>
    private SessionPackage CurrentPackage(int sessions) => Current(Package(sessions));

    private SessionPackage Current(SessionPackage package)
    {
        _packages.GetActiveByMemberAndTrainerAsync(new PackageParticipants(Gym, Member, Coach), Arg.Any<CancellationToken>())
            .Returns(package);
        return package;
    }

    /// <summary>The first delivery was counted against <paramref name="package"/>.</summary>
    private void AlreadyCountedBy(SessionPackage package)
    {
        package.UseSession(SessionId);
        _packages.FindByUsageSessionAsync(new PackageSessionRef(Gym, SessionId), Arg.Any<CancellationToken>())
            .Returns(package);
    }

    private static readonly DateOnly Today = GymCalendar.LocalDate(DateTime.UtcNow);

    public static TheoryData<DateOnly?, DateOnly> TrainingDays => new()
    {
        { Today.AddDays(-3), Today.AddDays(-3) }, // written down three days later
        { Today, Today },
        { null, Today }, // an event from before the day was sent with it
    };

    // A session held on the 31st and logged on the 1st is December's pay, not January's.
    [Theory]
    [MemberData(nameof(TrainingDays))]
    public async Task The_coach_is_paid_in_the_month_of_the_session(DateOnly? trainedOn, DateOnly payday)
    {
        TrainerEarningsRecord? pay = null;
        await _earnings.AddAsync(Arg.Do<TrainerEarningsRecord>(p => pay = p), Arg.Any<CancellationToken>());

        await CompleteAsync(trainedOn);

        GymCalendar.LocalDate(pay!.EarnedAt).Should().Be(payday);
    }

    private async Task CoachShouldBePaidAsync(int times) =>
        await _earnings.ReceivedWithAnyArgs(times).AddAsync(default!, default);

    [Fact]
    public async Task The_first_delivery_takes_one_session_off_the_package_and_pays_the_coach()
    {
        var package = CurrentPackage(sessions: 4);

        await CompleteAsync();

        package.RemainingSessions.Should().Be(3);
        _packages.Received(1).Update(package);
        await CoachShouldBePaidAsync(1);
        await _earnings.Received(1).AddAsync(
            Arg.Is<TrainerEarningsRecord>(r => r.TrainerId == Coach && r.SessionId == SessionId && r.RateApplied == 150m),
            Arg.Any<CancellationToken>());
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Reaching_three_sessions_left_sends_the_renewal_reminder()
    {
        var package = CurrentPackage(sessions: 7);
        for (var taken = 0; taken < 3; taken++)
            package.RecordLateCancelUsage(Guid.NewGuid());

        await CompleteAsync();

        _events.Received(1).Enqueue(Arg.Is<SessionPackageMilestoneReachedIntegrationEvent>(e =>
            e.PackageId == package.Id && e.MemberId == Member && e.TrainerId == Coach && e.Remaining == 3));
    }

    // He paid for 4 sessions, took the first, and was asked to renew the same evening.
    [Fact]
    public async Task The_first_session_of_a_small_package_asks_nobody_to_renew()
    {
        CurrentPackage(sessions: 4);

        await CompleteAsync();

        _events.DidNotReceive().Enqueue(Arg.Any<SessionPackageMilestoneReachedIntegrationEvent>());
    }

    /// <summary>What the gym, the coach and the member are told after the last session of <paramref name="package"/>.</summary>
    private async Task<List<string>> ToldAfterTheLastSessionOfAsync(SessionPackage package, params SessionPackage[] others)
    {
        Current(package);
        _packages.GetByMemberAsync(Gym, Member, Arg.Any<CancellationToken>()).Returns([package, .. others]);

        await CompleteAsync();

        return _events.ReceivedCalls()
            .SelectMany(call => call.GetArguments())
            .OfType<SessionPackageMilestoneReachedIntegrationEvent>()
            .Select(e => e.Milestone)
            .ToList();
    }

    [Fact]
    public async Task The_last_session_of_a_paid_package_is_told()
    {
        (await ToldAfterTheLastSessionOfAsync(Package(sessions: 1))).Should().Equal("package_finished");
    }

    [Fact]
    public async Task Sessions_that_were_a_gift_end_without_asking_for_a_renewal()
    {
        (await ToldAfterTheLastSessionOfAsync(Package(sessions: 1, perSession: 0m))).Should().BeEmpty();
    }

    // Sold before the last session, as desks do: "has not subscribed yet" went out about someone who paid.
    [Fact]
    public async Task Who_already_bought_is_not_said_to_have_left_after_the_trial()
    {
        (await ToldAfterTheLastSessionOfAsync(Package(sessions: 1, perSession: 0m, isTrial: true), Package(sessions: 10))).Should().BeEmpty();
    }

    [Fact]
    public async Task Who_already_renewed_is_not_asked_to_renew()
    {
        (await ToldAfterTheLastSessionOfAsync(Package(sessions: 1), Package(sessions: 10))).Should().BeEmpty();
        (await ToldAfterTheLastSessionOfAsync(Package(sessions: 2), Package(sessions: 10))).Should().BeEmpty();
    }

    // The member had no package, so nothing marks the session as counted; the coach's pay does.
    [Fact]
    public async Task Without_a_package_the_coach_is_paid_once_even_when_it_is_delivered_again()
    {
        await CompleteAsync();
        _earnings.ExistsForSessionAsync(Gym, Coach, SessionId, Arg.Any<CancellationToken>()).Returns(true);
        await CompleteAsync();

        await CoachShouldBePaidAsync(1);
    }

    [Fact]
    public async Task A_coach_with_no_rate_set_earns_nothing_but_the_session_still_counts()
    {
        _earnings.GetTrainerRateAsync(Gym, Coach, Arg.Any<CancellationToken>()).Returns((decimal?)null);
        var package = CurrentPackage(sessions: 8);

        await CompleteAsync();

        package.RemainingSessions.Should().Be(7);
        await CoachShouldBePaidAsync(0);
    }

    [Fact]
    public async Task Delivered_again_after_the_first_package_was_used_up_it_does_not_touch_the_next_package()
    {
        AlreadyCountedBy(Package(sessions: 1));
        var next = CurrentPackage(sessions: 8);

        await CompleteAsync();

        next.RemainingSessions.Should().Be(8);
        await CoachShouldBePaidAsync(0);
    }

    [Fact]
    public async Task Delivered_again_after_the_desk_reversed_the_session_it_neither_deducts_nor_pays_again()
    {
        var package = CurrentPackage(sessions: 4);
        AlreadyCountedBy(package);
        package.RestoreSession(SessionId);

        await CompleteAsync();

        package.RemainingSessions.Should().Be(4);
        await CoachShouldBePaidAsync(0);
    }
}
