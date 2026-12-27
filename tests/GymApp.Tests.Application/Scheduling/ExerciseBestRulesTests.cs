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
    private static ExerciseLogDetails Squat(decimal? kg) =>
        new() { ExerciseName = "Squat", OrderIndex = 0, Sets = 3, Reps = "10", Weight = kg };

    private static ExerciseLogDetails Plank(TimeSpan held) => new()
    {
        ExerciseName = "Plank", OrderIndex = 0, Sets = 1, Reps = "", Measure = ExerciseMeasure.Time,
        SetEntries = [new ExerciseSetEntry(null, null, (int)held.TotalSeconds)],
    };

    private static TimeSpan[] Seconds(params int[] seconds) => [.. seconds.Select(s => TimeSpan.FromSeconds(s))];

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

    // Lighter than the best, and only as heavy as it.
    public static TheoryData<ExerciseLogDetails[]> NoRecord => new()
    {
        new[] { Squat(60), Squat(80), Squat(70) },
        new[] { Squat(80), Squat(60), Squat(80) },
    };

    [Theory]
    [MemberData(nameof(NoRecord))]
    public void A_weight_not_above_the_heaviest_ever_is_no_record(ExerciseLogDetails[] sessions)
    {
        var squat = After(sessions);

        squat.Trend.LatestIsPersonalBest.Should().BeFalse();
        squat.Trend.BestWeight.Should().Be(80);
    }

    [Fact]
    public void A_weight_above_the_heaviest_ever_is_a_record()
    {
        var squat = After(Squat(60), Squat(80), Squat(81));

        squat.Trend.LatestIsPersonalBest.Should().BeTrue();
        squat.Trend.BestWeight.Should().Be(81);
    }

    private static bool IsRecord(params TimeSpan[] held) => After([.. held.Select(Plank)]).Trend.LatestIsPersonalBest;

    [Fact]
    public void A_hold_is_a_record_only_when_longer_than_the_longest_ever()
    {
        IsRecord(Seconds(40, 90, 60)).Should().BeFalse();
        IsRecord(Seconds(40, 90, 90)).Should().BeFalse();
        IsRecord(Seconds(40, 90, 91)).Should().BeTrue();
    }

    [Fact]
    public void Holding_exactly_the_target_time_meets_it()
    {
        var aimed = Plank(TimeSpan.FromSeconds(40)) with { Target = new ExerciseTarget(null, null, null, Seconds: 45) };

        After(aimed, Plank(TimeSpan.FromSeconds(45))).Trend.HitPreviousTarget.Should().BeTrue();
    }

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
        var entry = After(Squat(100m) with { Reps = "max" }).Entries.Single();

        entry.Weight.Should().Be(100m);
        entry.TotalReps.Should().Be(0);
        entry.EstimatedOneRepMax.Should().BeNull();
    }

    private static decimal? OneRepMax(ExerciseLogDetails lift) => After(lift).Entries.Single().EstimatedOneRepMax;

    [Fact]
    public void One_rep_max_is_the_lift_itself_for_one_rep_and_nothing_without_weight()
    {
        OneRepMax(Squat(100) with { Reps = "1" }).Should().Be(100);
        OneRepMax(Squat(60)).Should().Be(80);
        OneRepMax(Squat(0)).Should().BeNull();
    }
}
