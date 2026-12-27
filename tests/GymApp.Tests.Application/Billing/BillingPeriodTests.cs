using GymApp.Common.Application.Abstractions;
using GymApp.Modules.Billing.Application.Queries.Analytics;
using GymApp.Modules.Billing.Application.Queries.GetTrainerEarnings;
using GymApp.Modules.Billing.Application.Queries.Revenue;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Billing.Domain.ValueObjects;
using static GymApp.Tests.Application.Billing.BillingSamples;

namespace GymApp.Tests.Application.Billing;

/// <summary>
/// "This month" and "today" on the money pages are the gym's (Cairo). The clock here says 01:00 on
/// 1 December in Cairo, when UTC is still on 30 November.
/// </summary>
public class BillingPeriodTests
{
    private static readonly DateTime FirstOfDecemberAt1Am = new(2026, 11, 30, 23, 0, 0, DateTimeKind.Utc);
    private static readonly DateTime SessionOn30NovemberAt2330 = new(2026, 11, 30, 21, 30, 0, DateTimeKind.Utc);
    private static readonly DateTime SessionOnTheFirstAt0030 = new(2026, 11, 30, 22, 30, 0, DateTimeKind.Utc);
    private static readonly DateTime SessionOnTheSecondAt0030 = new(2026, 12, 1, 22, 30, 0, DateTimeKind.Utc);

    private readonly ITrainerEarningsRepository _earnings = Substitute.For<ITrainerEarningsRepository>();

    [Fact]
    public async Task What_a_coach_earned_this_month_starts_at_the_gyms_midnight_on_the_first()
    {
        (await SessionsPaidAsync(SessionOnTheFirstAt0030)).Should().Be(1);
        (await SessionsPaidAsync(SessionOn30NovemberAt2330)).Should().Be(0);
    }

    [Fact]
    public async Task What_a_coach_earned_on_one_day_is_that_day_at_the_gym()
    {
        var theFirst = new DateOnly(2026, 12, 1);

        (await SessionsPaidAsync(SessionOnTheFirstAt0030, theFirst)).Should().Be(1);
        (await SessionsPaidAsync(SessionOn30NovemberAt2330, theFirst)).Should().Be(0);
        (await SessionsPaidAsync(SessionOnTheSecondAt0030, theFirst)).Should().Be(0);
    }

    /// <summary>How many of the coach's sessions count, when there is one, earned at <paramref name="earnedAt"/>.</summary>
    private async Task<int> SessionsPaidAsync(DateTime earnedAt, DateOnly? day = null)
    {
        var session = TrainerEarningsRecord.Create(new TrainerEarningsDetails
        {
            GymId = Gym, TrainerId = Coach, SessionId = Guid.NewGuid(), MemberId = Member, RateApplied = 150m,
        });
        _earnings.GetByTrainerAsync(default, default, default, default, default).ReturnsForAnyArgs(call =>
            call.ArgAt<DateTime>(2) <= earnedAt && earnedAt <= call.ArgAt<DateTime>(3)
                ? new[] { session }
                : Array.Empty<TrainerEarningsRecord>());
        var clock = Substitute.For<IDateTimeProvider>();
        clock.UtcNow.Returns(FirstOfDecemberAt1Am);

        var result = await new GetTrainerEarningsQueryHandler(_earnings, clock)
            .Handle(new GetTrainerEarningsQuery(Gym, Coach, day, day), CancellationToken.None);

        return result.Value.TotalSessions;
    }

    // Otherwise money taken after midnight is missing from the dashboard until 02:00.
    [Fact]
    public void Revenue_with_no_dates_covers_a_year_up_to_today_at_the_gym()
    {
        RevenuePeriod.Of(null, null, FirstOfDecemberAt1Am)
            .Should().Be(new RevenuePeriod(new DateOnly(2025, 12, 1), new DateOnly(2026, 12, 1)));
    }

    [Fact]
    public void Revenue_for_chosen_days_covers_those_days()
    {
        var (from, to) = (new DateOnly(2026, 10, 1), new DateOnly(2026, 10, 31));

        RevenuePeriod.Of(from, to, FirstOfDecemberAt1Am).Should().Be(new RevenuePeriod(from, to));
        RevenuePeriod.Of(null, to, FirstOfDecemberAt1Am).From.Should().Be(new DateOnly(2025, 10, 31));
    }

    [Fact]
    public void A_gym_that_signed_up_after_midnight_on_the_first_counts_in_the_new_month()
    {
        var growth = GymGrowth.Build(
            new[] { SessionOnTheFirstAt0030, SessionOn30NovemberAt2330, new DateTime(2026, 6, 30, 22, 0, 0, DateTimeKind.Utc) },
            FirstOfDecemberAt1Am);

        growth.Select(p => (p.Date, p.Value)).Should().Equal(
            ("2026-07-01", 1m), ("2026-08-01", 0m), ("2026-09-01", 0m), ("2026-10-01", 0m), ("2026-11-01", 1m), ("2026-12-01", 1m));
    }
}
