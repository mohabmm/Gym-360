using FluentAssertions;
using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Scheduling.Application.Queries.GetExerciseProgress;
using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.ValueObjects;

namespace GymApp.Tests.Application.Scheduling;

/// <summary>pt.exercise_progress: how the member's board is built from the coach's logs.</summary>
public sealed class ExerciseProgressCalculatorTests
{
    private static readonly Guid Member = Guid.NewGuid();
    private static readonly Guid Coach = Guid.NewGuid();
    private static readonly Guid Gym = Guid.NewGuid();

    private static readonly ExerciseLogDetails BenchPress = Lift("Bench press");
    private static readonly ExerciseLogDetails Row = Lift("Barbell row");

    /// <summary>When a session happened (day of November 2026) and the coach's day label.</summary>
    private sealed record On(int Day, string? Label = null, string? Note = null);

    public sealed record TargetCase(string Reps, decimal Weight, bool Hit);

    public sealed record RepsCase(string Reps, int Sets, int[] Expected);

    private static ExerciseLogDetails Lift(string name) => new() { ExerciseName = name, OrderIndex = 0, Sets = 3, Reps = "10" };

    private static Session Logged(On on, params ExerciseLogDetails[] logs)
    {
        var session = Session.LogCompleted(
            new SessionParticipants(Gym, Coach, Member),
            new SessionSchedule(new DateOnly(2026, 11, on.Day), new TimeOnly(18, 0), 60),
            on.Note);
        session.SetDayLabel(on.Label);
        foreach (var log in logs)
            session.AddExerciseLog(log);
        return session;
    }

    private static PtProgressScope TrialOf(params Session[] sessions) =>
        new(sessions.Select(s => s.Id).ToHashSet(), 20, HasPaidPackage: false);

    private static ExerciseProgressDtoAccess Board(params Session[] sessions) =>
        new(ExerciseProgressCalculator.Build(sessions, TrialOf(sessions)));

    [Fact]
    public void Empty_history_gives_an_empty_trial_board()
    {
        var board = ExerciseProgressCalculator.Build(Array.Empty<Session>(), PtProgressScope.None);

        board.Exercises.Should().BeEmpty();
        board.Summary.IsTrialView.Should().BeTrue();
        board.Summary.FirstSessionDate.Should().BeNull();
    }

    /// <summary>
    /// C-14: «سحب عالي» typed by hand in one session and «السحب العالي / Lat Pulldown» read from the
    /// voice report in the next were two exercises, so the client's progress was cut in two.
    /// </summary>
    [Fact]
    public void The_same_exercise_typed_by_hand_or_picked_from_the_library_is_one_line_of_progress()
    {
        var byHand = Logged(new On(1), Lift("سحب عالي") with { Weight = 40m });
        var fromReport = Logged(new On(3), Lift("Lat Pulldown") with { ExerciseNameAr = "السحب العالي", Weight = 45m });
        var inEnglish = Logged(new On(5), Lift("lat  pulldown") with { Weight = 50m }, Lift("سحب أرضي"));

        var board = ExerciseProgressCalculator.Build([byHand, fromReport, inEnglish], TrialOf(byHand, fromReport, inEnglish));

        board.Exercises.Should().HaveCount(2, "the seated row is another pull");
        board.Exercises[0].Entries.Select(e => e.Weight).Should().Equal(40m, 45m, 50m);
        board.Sessions.Should().OnlyContain(s => s.ExerciseKeys.Contains(board.Exercises[0].Key));
    }

    [Fact]
    public void Muscle_groups_follow_the_library_id_and_the_latest_linked_log()
    {
        var squatId = Guid.NewGuid();
        var typed = Logged(new On(1), Lift("Squat") with { Weight = 80m });
        var linked = Logged(new On(5), Lift("Squat") with { ExerciseId = squatId, Weight = 85m });
        var muscles = new Dictionary<Guid, IReadOnlyList<string>> { [squatId] = new[] { "Legs", "Glutes" } };

        var board = ExerciseProgressCalculator.Build(new[] { typed, linked }, TrialOf(typed, linked), muscles);

        var squat = board.Exercises.Should().ContainSingle("a squat typed by hand and one from the library are the squat").Subject;
        squat.MuscleGroups.Should().Equal("Legs", "Glutes");
        squat.Entries.Should().HaveCount(2);
        ExerciseProgressCalculator.ExerciseIdsOf(new[] { typed, linked }).Should().Equal(squatId);
    }

    [Fact]
    public void Without_a_lookup_every_exercise_has_no_muscle_groups_and_sessions_keep_their_length()
    {
        var board = Board(Logged(new On(2), BenchPress with { Weight = 60m })).Dto;

        board.Exercises.Single().MuscleGroups.Should().BeEmpty();
        board.Sessions.Single().DurationMinutes.Should().Be(60);
    }

    [Fact]
    public void Sessions_are_grouped_by_day_label_with_their_exercises()
    {
        var push = Logged(new On(1, "Push Day"), BenchPress with { Weight = 60m }, Lift("Shoulder press") with { Weight = 30m });
        var pull = Logged(new On(3, "Pull Day"), Row with { Weight = 50m });
        var push2 = Logged(new On(8, "Push Day"), BenchPress with { Weight = 62.5m });

        var board = Board(push, pull, push2).Dto;

        board.Days.Select(d => d.Label).Should().Equal("Push Day", "Pull Day");
        board.Days[0].ExerciseKeys.Should().Equal("bench press", "shoulder press");
        board.Days[0].LastTrained.Should().Be(new DateOnly(2026, 11, 8));
    }

    [Fact]
    public void The_board_starts_with_what_was_trained_first_and_a_day_with_what_was_done_on_it_last()
    {
        var first = Logged(new On(1, "Push Day"), BenchPress, Lift("Dips"));
        var last = Logged(new On(8, "Push Day"), Lift("Flys") with { OrderIndex = 1 }, Lift("Dips") with { OrderIndex = 0 });

        var board = Board(first, last).Dto;

        board.Exercises.Select(e => e.Name).Should().Equal("Bench press", "Dips", "Flys");
        board.Days.Single().ExerciseKeys.Should().Equal("dips", "flys", "bench press");
        board.Summary.LastSessionDate.Should().Be(new DateOnly(2026, 11, 8));
    }

    [Fact]
    public void Sessions_list_each_logged_session_with_its_exercises_in_the_coachs_order()
    {
        var first = Logged(new On(1, "Push Day"), BenchPress with { OrderIndex = 1 }, Lift("Shoulder press") with { OrderIndex = 0 });
        var second = Logged(new On(4), Row);

        var sessions = Board(first, second).Dto.Sessions;

        sessions.Select(s => s.SessionId).Should().Equal(first.Id, second.Id);
        sessions.Select(s => s.SessionNumber).Should().Equal(1, 2);
        sessions[0].ExerciseKeys.Should().Equal("shoulder press", "bench press");
        sessions[0].DayLabel.Should().Be("Push Day");
        sessions[0].Date.Should().Be(new DateOnly(2026, 11, 1));
        sessions[0].IsTrialSession.Should().BeTrue();
        sessions[1].DayLabel.Should().BeNull();
    }

    [Fact]
    public void Every_entry_is_flagged_as_it_stood_on_that_day()
    {
        var target = new ExerciseTarget(3, "10", 62.5m);
        var entries = Board(
                Logged(new On(1), BenchPress with { Weight = 60m, Target = target }),
                Logged(new On(3), BenchPress with { Weight = 62.5m }),
                Logged(new On(5), BenchPress with { Weight = 60m }))
            .Single.Entries;

        entries.Select(e => e.IsPersonalBest).Should().Equal(false, true, false);
        entries.Select(e => e.HitPreviousTarget).Should().Equal(null, true, null);
    }

    [Fact]
    public void A_session_carries_the_coachs_recap_once_written()
    {
        var withRecap = Logged(new On(1), BenchPress);
        withRecap.LogTrainerSession(new TrainerLogDetails
        {
            ExercisesPerformed = "Bench",
            ClientEffortRating = 4,
            Feedback = "Great energy today",
            NextSessionFocus = "Add 2.5 kg on bench",
            AttendanceConfirmed = true,
        });
        var withoutRecap = Logged(new On(2), BenchPress);

        var sessions = Board(withRecap, withoutRecap).Dto.Sessions;

        sessions[0].CoachRecap.Should().Be(new Modules.Scheduling.Application.DTOs.SessionCoachRecapDto(
            "Great energy today", "Add 2.5 kg on bench", 4));
        sessions[1].CoachRecap.Should().BeNull();
    }

    /// <summary>
    /// The coach wrote a note while recording the session, then its exercises: the client saw the
    /// exercises and "your coach is writing", never the note.
    /// </summary>
    [Fact]
    public void The_note_a_coach_writes_while_recording_a_session_is_what_the_client_reads_from_them()
    {
        var session = Board(Logged(new On(1, Note: "Add 2 kg next time"), BenchPress)).Dto.Sessions.Single();

        session.CoachRecap.Should().Be(new Modules.Scheduling.Application.DTOs.SessionCoachRecapDto("Add 2 kg next time", null, 0));
    }

    [Fact]
    public void The_full_recap_written_later_takes_the_place_of_the_quick_note()
    {
        var session = Logged(new On(1, Note: "Quick note"), BenchPress);
        session.LogTrainerSession(new TrainerLogDetails
        {
            ExercisesPerformed = "Bench",
            ClientEffortRating = 4,
            Feedback = "The whole story",
            AttendanceConfirmed = true,
        });

        Board(session).Dto.Sessions.Single().CoachRecap!.Feedback.Should().Be("The whole story");
    }

    [Fact]
    public void What_a_booked_session_was_planned_for_is_not_the_coachs_word_after_it()
    {
        var booked = Session.Create(
            new SessionParticipants(Gym, Coach, Member),
            new SessionSchedule(new DateOnly(2026, 11, 1), new TimeOnly(18, 0), 60),
            Modules.Scheduling.Domain.Enums.SessionType.PersonalTraining,
            "Legs");
        booked.AddExerciseLog(BenchPress);

        Board(booked).Dto.Sessions.Single().CoachRecap.Should().BeNull();
    }

    [Fact]
    public void Summary_counts_logged_and_trial_sessions()
    {
        var summary = Board(Logged(new On(1), BenchPress), Logged(new On(2), BenchPress)).Dto.Summary;

        summary.SessionsLogged.Should().Be(2);
        summary.TrialSessionsUsed.Should().Be(2);
        summary.TrialSessionsTotal.Should().Be(20);
    }

    [Fact]
    public void Same_exercise_matches_by_name_ignoring_case_and_spacing()
    {
        var board = Board(Logged(new On(1), Lift("Bench  Press")), Logged(new On(4), Lift("bench press"))).Dto;

        board.Exercises.Should().ContainSingle().Which.Entries.Select(e => e.SessionNumber).Should().Equal(1, 2);
        board.Days.Should().ContainSingle(d => d.Label == null);
    }

    // Working sets read before the warm-up made the warm-up the exercise's last weight and next target.
    [Fact]
    public void An_exercise_done_twice_in_a_session_is_read_in_the_order_it_was_done()
    {
        var workingSets = Lift("Bench press") with { OrderIndex = 2, Weight = 80m };
        var warmUp = Lift("Bench press") with { OrderIndex = 0, Weight = 40m };

        var bench = Board(Logged(new On(1), workingSets, warmUp)).Dto.Exercises.Single();

        bench.Entries.Select(e => e.Weight).Should().Equal(40m, 80m);
        bench.Trend.LatestWeight.Should().Be(80m);
    }

    // One session of 40 kg warm-up and 80 kg sets read as "the client got 100% stronger".
    [Fact]
    public void A_warm_up_is_not_progress_and_is_not_what_the_target_is_checked_against()
    {
        var target = new ExerciseTarget(3, "10", 80m);
        var warmUp = Lift("Bench press") with { OrderIndex = 0, Weight = 40m };
        var working = Lift("Bench press") with { OrderIndex = 1, Weight = 80m, Target = target };
        var lastWarmUp = Lift("Bench press") with { OrderIndex = 2, Weight = 30m };

        var once = Board(Logged(new On(1), warmUp, working, lastWarmUp)).Dto.Exercises.Single();
        var twice = Board(Logged(new On(1), warmUp, working), Logged(new On(3), warmUp, working)).Dto.Exercises.Single();

        once.Trend.WeightChangePercent.Should().Be(0);
        once.Trend.LatestWeight.Should().Be(80m);
        once.NextTarget.Should().Be(target);
        once.Entries.Should().OnlyContain(e => !e.IsPersonalBest && e.HitPreviousTarget == null);
        twice.Trend.WeightChangePercent.Should().Be(0);
        twice.Trend.HitPreviousTarget.Should().BeTrue();
        twice.Entries.Select(e => e.HitPreviousTarget).Should().Equal(null, null, null, true);
    }

    [Fact]
    public void Library_exercise_id_wins_over_the_name()
    {
        var id = Guid.NewGuid();

        var board = Board(
            Logged(new On(1), Lift("Squat") with { ExerciseId = id }),
            Logged(new On(4), Lift("Back squat") with { ExerciseId = id })).Dto;

        board.Exercises.Should().ContainSingle(e => e.Key == id.ToString());
    }

    [Fact]
    public void Entry_reports_total_reps_volume_and_one_rep_max()
    {
        var entry = Board(Logged(new On(1), BenchPress with { Reps = "10,8,8", Weight = 60m })).Single.Entries[0];

        entry.TotalReps.Should().Be(26);
        entry.Volume.Should().Be(1560m);
        entry.EstimatedOneRepMax.Should().Be(80m); // 60 × (1 + 10/30)
    }

    [Fact]
    public void Trend_reports_change_and_personal_best()
    {
        var trend = Board(
            Logged(new On(1), BenchPress with { Reps = "10,8,8", Weight = 60m }),
            Logged(new On(4), BenchPress with { Reps = "10,10,8", Weight = 67.5m })).Single.Trend;

        trend.WeightChangePercent.Should().Be(12.5m);
        trend.LatestVolume.Should().Be(1890m);
        trend.LatestIsPersonalBest.Should().BeTrue();
    }

    [Fact]
    public void Same_weight_with_more_reps_is_a_personal_best_and_fewer_is_not()
    {
        var s1 = Logged(new On(1), Row with { Reps = "8", Weight = 50m });
        var s2 = Logged(new On(2), Row with { Reps = "10", Weight = 50m });
        var s3 = Logged(new On(3), Row with { Reps = "9", Weight = 50m });

        Board(s1, s2).Single.Trend.LatestIsPersonalBest.Should().BeTrue();
        Board(s1, s2, s3).Single.Trend.LatestIsPersonalBest.Should().BeFalse();
    }

    // First time with no weight written, the next time the coach types 0 kg: the same thing. The board
    // used to crash here, so the member could not open it at all.
    [Theory]
    [InlineData("12", true)]
    [InlineData("8", false)]
    public void Zero_kg_after_a_bodyweight_session_is_compared_by_reps(string reps, bool best)
    {
        var pullUp = Board(
            Logged(new On(1), Lift("Pull up")),
            Logged(new On(4), Lift("Pull up") with { Weight = 0m, Reps = reps })).Single;

        pullUp.Trend.LatestIsPersonalBest.Should().Be(best);
    }

    [Fact]
    public void Single_bodyweight_entry_has_no_volume_or_change()
    {
        var pushUp = Board(Logged(new On(1), Lift("Push-up") with { Reps = "15" })).Single;

        pushUp.Entries[0].Volume.Should().BeNull();
        pushUp.Trend.WeightChangePercent.Should().BeNull();
        pushUp.Trend.HitPreviousTarget.Should().BeNull();
    }

    public static TheoryData<TargetCase> TargetCases => new()
    {
        new TargetCase("10,10,10", 62.5m, true),
        new TargetCase("10,10,9", 62.5m, false),
        new TargetCase("10,10,10", 60m, false),
    };

    [Theory]
    [MemberData(nameof(TargetCases))]
    public void Latest_session_is_checked_against_the_previous_target(TargetCase c)
    {
        var bench = Board(
            Logged(new On(1), BenchPress with { Reps = "10,8,8", Weight = 60m, Target = new ExerciseTarget(3, "10", 62.5m) }),
            Logged(new On(4), BenchPress with { Reps = c.Reps, Weight = c.Weight })).Single;

        bench.Trend.HitPreviousTarget.Should().Be(c.Hit);
        bench.NextTarget.Should().BeNull();
    }

    [Fact]
    public void Paid_member_sees_trial_and_paid_sessions_with_trial_ones_marked()
    {
        var trial = Logged(new On(1), Lift("Squat") with { Weight = 80m });
        var paid = Logged(new On(20), Lift("Squat") with { Weight = 90m });
        var scope = new PtProgressScope(new HashSet<Guid> { trial.Id }, 3, HasPaidPackage: true);

        var board = ExerciseProgressCalculator.Build(new[] { trial, paid }, scope);

        board.Summary.IsTrialView.Should().BeFalse();
        board.Exercises.Single().Entries.Select(e => e.IsTrialSession).Should().Equal(true, false);
    }

    public static TheoryData<RepsCase> RepsCases => new()
    {
        new RepsCase("10", 3, new[] { 10, 10, 10 }),
        new RepsCase("10,8,6", 3, new[] { 10, 8, 6 }),
        new RepsCase("8-12", 2, new[] { 8, 8 }),
        new RepsCase("١٠", 3, new[] { 10, 10, 10 }), // an Arabic keyboard writes these digits and this comma
        new RepsCase("١٢،١٠،٨", 3, new[] { 12, 10, 8 }),
        new RepsCase("٨-١٢", 2, new[] { 8, 8 }),
        new RepsCase("abc", 3, Array.Empty<int>()),
    };

    [Theory]
    [MemberData(nameof(RepsCases))]
    public void Reps_text_is_read_per_set(RepsCase c)
    {
        RepsParser.PerSet(c.Reps, c.Sets).Should().Equal(c.Expected);
    }

    private sealed record ExerciseProgressDtoAccess(Modules.Scheduling.Application.DTOs.ExerciseProgressDto Dto)
    {
        public Modules.Scheduling.Application.DTOs.ExerciseHistoryDto Single => Dto.Exercises.Single();
    }
}
