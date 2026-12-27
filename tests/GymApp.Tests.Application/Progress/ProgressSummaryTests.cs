using GymApp.Common.Application.Abstractions;
using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Progress.Application.DTOs;
using GymApp.Modules.Progress.Application.Queries.GetClientProgress;
using GymApp.Modules.Progress.Application.Queries.GetProgressDashboard;
using GymApp.Modules.Progress.Domain.Entities;
using GymApp.Modules.Progress.Domain.Enums;
using GymApp.Modules.Progress.Domain.Repositories;
using GymApp.Modules.Progress.Domain.ValueObjects;

namespace GymApp.Tests.Application.Progress;

/// <summary>
/// The numbers on the member's home and progress screens, and the same member as his coach sees
/// him. "Now" is Saturday 2 January 2027, 00:30 in Cairo: still 1 January in UTC.
/// </summary>
public sealed class ProgressSummaryTests
{
    private readonly Guid _member = Guid.NewGuid();
    private readonly Guid _gym = Guid.NewGuid();
    private readonly Guid _coach = Guid.NewGuid();

    private readonly IBodyMetricEntryRepository _metrics = Substitute.For<IBodyMetricEntryRepository>();
    private readonly IProgressPhotoRepository _photos = Substitute.For<IProgressPhotoRepository>();
    private readonly IStreakRepository _streaks = Substitute.For<IStreakRepository>();
    private readonly ITrainerAssignmentLookup _assignments = Substitute.For<ITrainerAssignmentLookup>();
    private readonly IDateTimeProvider _clock = Substitute.For<IDateTimeProvider>();

    public ProgressSummaryTests()
    {
        _clock.UtcNow.Returns(new DateTime(2027, 1, 1, 22, 30, 0, DateTimeKind.Utc));
        _assignments.GetClientsForTrainerAsync(_coach, _gym, Arg.Any<CancellationToken>()).Returns(new List<Guid> { _member });
        _photos.GetCountAsync(_member, _gym, Arg.Any<CancellationToken>()).Returns(6);
        HasEntries();
    }

    private async Task<ProgressDashboardResponse> Dashboard() =>
        (await new GetProgressDashboardQueryHandler(_metrics, _photos, _streaks, _clock)
            .Handle(new GetProgressDashboardQuery(_member, _gym), default)).Value;

    private async Task<ClientProgressResponse> AsTheCoachSeesIt() =>
        (await new GetClientProgressQueryHandler(_metrics, _photos, _streaks, _assignments, _clock)
            .Handle(new GetClientProgressQuery(_coach, _member, _gym), default)).Value;

    private BodyMetricEntry Entry(string date, BodyMetricReading reading) => BodyMetricEntry.Create(new BodyMetricEntryDetails
    {
        UserId = _member, GymId = _gym, Date = DateOnly.Parse(date), Source = MetricSource.SelfReported, LoggedBy = _member, Reading = reading,
    }).Value;

    private void HasEntries(params BodyMetricEntry[] entries)
    {
        _metrics.GetByUserAsync(_member, _gym, Arg.Any<DateRange>(), Arg.Any<CancellationToken>()).Returns(entries.ToList());
        _metrics.GetLatestAsync(_member, _gym, Arg.Any<CancellationToken>()).Returns(entries.MaxBy(e => e.Date));
    }

    private void HasStreak(StreakType type, int days, DateOnly lastDay)
    {
        var streak = Streak.Create(_member, _gym, type).Value;
        for (var i = days - 1; i >= 0; i--)
            streak.RecordActivity(lastDay.AddDays(-i));
        _streaks.GetByUserAndTypeAsync(_member, _gym, type, Arg.Any<CancellationToken>()).Returns(streak);
    }

    private static BodyMetricReading Kg(decimal? kg, decimal? fat = null) => new() { Weight = kg, WeightUnit = WeightUnit.Kg, BodyFatPercentage = fat };

    [Fact]
    public async Task A_streak_kept_up_until_yesterday_is_shown()
    {
        HasStreak(StreakType.DailyWorkout, days: 5, lastDay: new DateOnly(2027, 1, 1));
        HasStreak(StreakType.DailyCheckIn, days: 3, lastDay: new DateOnly(2027, 1, 2));

        var mine = await Dashboard();

        mine.CurrentWorkoutStreak.Should().Be(5);
        mine.CurrentCheckInStreak.Should().Be(3);
        mine.PhotoCount.Should().Be(6);
        (await AsTheCoachSeesIt()).CurrentWorkoutStreak.Should().Be(5);
    }

    // The number was only changed by the next workout, so a member who stopped in November still saw
    // "5 days" on his home screen, and his week drawn as five days of training.
    [Theory]
    [InlineData("2026-12-31")]
    [InlineData("2026-11-01")]
    public async Task A_member_who_stopped_coming_has_no_current_streak_but_keeps_his_best(string lastDay)
    {
        HasStreak(StreakType.DailyWorkout, days: 5, DateOnly.Parse(lastDay));
        HasStreak(StreakType.DailyCheckIn, days: 4, DateOnly.Parse(lastDay));

        var mine = await Dashboard();
        var coachView = await AsTheCoachSeesIt();

        new[] { mine.CurrentWorkoutStreak, mine.CurrentCheckInStreak, coachView.CurrentWorkoutStreak }.Should().AllBeEquivalentTo(0);
        new[] { mine.LongestWorkoutStreak, mine.LongestCheckInStreak, coachView.LongestWorkoutStreak }.Should().Equal(5, 4, 5);
    }

    [Fact]
    public async Task Weight_and_fat_change_run_from_the_first_entry_to_the_latest()
    {
        HasEntries(Entry("2026-12-01", Kg(92m, 26m)), Entry("2026-09-01", Kg(95m, 30m)), Entry("2026-12-20", Kg(91m, 25m)));

        var mine = await Dashboard();
        var coachView = await AsTheCoachSeesIt();

        (mine.WeightChangeFromFirst, mine.BodyFatChangeFromFirst).Should().Be((-4m, -5m));
        (coachView.WeightChangeFromFirst, coachView.BodyFatChangeFromFirst).Should().Be((-4m, -5m));
        mine.LatestMetrics!.Weight.Should().Be(91m);
        coachView.LatestMetrics!.Weight.Should().Be(91m);
    }

    // A tape-only check-in has no weight: it must not wipe the four kilos he already lost.
    [Fact]
    public async Task An_entry_without_a_weight_does_not_hide_the_weight_lost()
    {
        var tapeOnly = new BodyMetricReading { WeightUnit = WeightUnit.Kg, Measurements = new BodyMeasurements { Waist = 88m, MeasurementUnit = MeasurementUnit.Cm } };
        HasEntries(Entry("2026-09-01", Kg(95m)), Entry("2026-12-01", Kg(91m, 25m)), Entry("2026-12-20", tapeOnly));

        var mine = await Dashboard();

        mine.WeightChangeFromFirst.Should().Be(-4m);
        mine.BodyFatChangeFromFirst.Should().BeNull("fat was measured only once");
    }

    // 90 kg, then 198.4 lb (the same weight): it used to read as 108 gained.
    [Fact]
    public async Task Weights_in_different_units_are_compared_in_kg()
    {
        HasEntries(
            Entry("2026-09-01", Kg(90m)),
            Entry("2026-12-01", new BodyMetricReading { Weight = 198.4m, WeightUnit = WeightUnit.Lbs }));

        (await Dashboard()).WeightChangeFromFirst.Should().Be(0m);
    }

    [Fact]
    public async Task A_new_member_sees_nothing_measured_instead_of_an_error()
    {
        var mine = await Dashboard();
        var coachView = await AsTheCoachSeesIt();

        mine.LatestMetrics.Should().BeNull();
        coachView.LatestMetrics.Should().BeNull();
        mine.WeightChangeFromFirst.Should().BeNull();
        (mine.CurrentWorkoutStreak, mine.LongestWorkoutStreak).Should().Be((0, 0));
    }

    [Fact]
    public async Task The_coach_sees_the_ten_latest_entries_oldest_first()
    {
        HasEntries(Enumerable.Range(1, 12).Select(day => Entry($"2026-12-{day:D2}", Kg(100m - day))).ToArray());

        var recent = (await AsTheCoachSeesIt()).RecentMetrics;

        recent.Select(m => m.Date.Day).Should().Equal(Enumerable.Range(3, 10));
    }
}
