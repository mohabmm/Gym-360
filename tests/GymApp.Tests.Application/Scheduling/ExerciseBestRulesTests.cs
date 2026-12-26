using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Scheduling.Application.DTOs;
using GymApp.Modules.Scheduling.Application.Queries.GetExerciseProgress;
using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.ValueObjects;

namespace GymApp.Tests.Application.Scheduling;

/// <summary>
/// "Best so far" compares with everything before, not just the last time: a member who comes back
/// lighter after an injury is not told every session is a record.
/// </summary>
public sealed class ExerciseBestRulesTests
{
    private static ExerciseLogDetails Squat(decimal? kg, string reps = "10") =>
        new() { ExerciseName = "Squat", OrderIndex = 0, Sets = 3, Reps = reps, Weight = kg };

    private static ExerciseLogDetails Plank(int seconds, ExerciseTarget? target = null) => new()
    {
        ExerciseName = "Plank", OrderIndex = 0, Sets = 1, Reps = "", Measure = ExerciseMeasure.Time, Target = target,
        SetEntries = [new ExerciseSetEntry(null, null, seconds)],
    };

    private static ExerciseHistoryDto After(params ExerciseLogDetails[] sessions)
    {
        var logged = sessions.Select((log, i) =>
        {
            var session = Session.LogCompleted(
                new SessionParticipants(Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid()),
                new SessionSchedule(new DateOnly(2026, 11, 1 + i), new TimeOnly(18, 0), 60),
                notes: null);
            session.AddExerciseLog(log);
            return session;
        }).ToList();
        return ExerciseProgressCalculator.Build(logged, PtProgressScope.None).Exercises.Single();
    }

    [Theory]
    [InlineData(60, 80, 70, false)]
    [InlineData(60, 80, 81, true)]
    [InlineData(80, 60, 80, false)]
    public void Weight_is_a_record_only_above_the_heaviest_ever(int first, int second, int latest, bool best)
    {
        var squat = After(Squat(first), Squat(second), Squat(latest));

        squat.Trend.LatestIsPersonalBest.Should().Be(best);
        squat.Trend.BestWeight.Should().Be(Math.Max(80, latest));
    }

    [Theory]
    [InlineData(40, 90, 60, false)]
    [InlineData(40, 90, 90, false)]
    [InlineData(40, 90, 91, true)]
    public void A_hold_is_a_record_only_when_longer_than_the_longest_ever(int first, int second, int latest, bool best) =>
        After(Plank(first), Plank(second), Plank(latest)).Trend.LatestIsPersonalBest.Should().Be(best);

    [Fact]
    public void Holding_exactly_the_target_time_meets_it() =>
        After(Plank(40, new ExerciseTarget(null, null, null, Seconds: 45)), Plank(45)).Trend.HitPreviousTarget.Should().BeTrue();

    [Fact]
    public void Sets_of_different_weights_count_the_heaviest_as_the_session_weight()
    {
        var pyramid = Squat(null) with { SetEntries = [new(12, 60m, null), new(8, 80m, null), new(6, 70m, null)] };

        After(pyramid).Entries.Single().Weight.Should().Be(80m);
    }

    // "Max" is what coaches write for "as many as you can": no reps to count, but the kg still shows.
    [Fact]
    public void Reps_written_as_words_still_show_the_weight_lifted()
    {
        var entry = After(Squat(100m, "max")).Entries.Single();

        entry.Weight.Should().Be(100m);
        entry.TotalReps.Should().Be(0);
        entry.EstimatedOneRepMax.Should().BeNull();
    }

    [Theory]
    [InlineData("1", 100, 100)]
    [InlineData("10", 60, 80)]
    [InlineData("10", 0, null)]
    public void One_rep_max_is_the_lift_itself_for_one_rep_and_nothing_without_weight(string reps, int kg, int? expected) =>
        After(Squat(kg, reps)).Entries.Single().EstimatedOneRepMax.Should().Be(expected);
}
