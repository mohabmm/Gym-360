namespace GymApp.Api.Startup.StartOver;

/// <summary>One table: rows <see cref="Where"/> picks are deleted, or changed when <see cref="Set"/> says how.</summary>
internal sealed record StartOverStep(string Module, string Table, string Where, string? Set = null);

/// <summary>
/// Every place of a gym's tables that is tied to the people who start over, children before parents.
/// The names come from here only, never from a request. The lists the conditions read are filled per
/// gym first: <c>#people</c>, their <c>#packages</c> and <c>#sessions</c> (the coach's with other
/// members too), and <c>#mentions</c>, all those ids, their payments and stories as text for the columns that hold JSON.
/// </summary>
internal static class StartOverSteps
{
    private const string People = "(SELECT Id FROM #people)";
    private const string Packages = "(SELECT Id FROM #packages)";
    private const string Sessions = "(SELECT Id FROM #sessions)";
    private const string PaidByOrFor = $"MemberId IN {People} OR ReferenceId IN {Packages}";
    private const string MemberOrCoach = $"MemberId IN {People} OR TrainerId IN {People}";

    /// <summary>{g} is the gym's own prefix.</summary>
    public const string FillPackages = $"INSERT #packages SELECT Id FROM [{{g}}_billing].session_packages WHERE {MemberOrCoach};";
    public const string FillSessions = $"INSERT #sessions SELECT Id FROM [{{g}}_scheduling].sessions WHERE {MemberOrCoach};";

    public const string FillMentions = $$"""
        TRUNCATE TABLE #mentions;
        INSERT #mentions SELECT CONVERT(nvarchar(36), Id) FROM
            (SELECT Id FROM #people UNION SELECT Id FROM #packages UNION SELECT Id FROM #sessions
             UNION SELECT Id FROM [{g}_billing].payments WHERE {{PaidByOrFor}}
             UNION SELECT Id FROM [{g}_progress].success_stories WHERE UserId IN {{People}}) ids;
        """;

    public static readonly IReadOnlyList<StartOverStep> OfAGym =
    [
        .. Billing(), .. Scheduling(), .. Gyms(), .. Training(),
        .. Progress(), .. Nutrition(), .. Communication(), .. Gamification(), .. Outbox("outbox"),
    ];

    /// <summary>The accounts themselves, last. This schema is shared by all gyms and has no prefix.</summary>
    public static readonly IReadOnlyList<StartOverStep> OfTheAccounts =
    [
        .. Outbox("identity"),
        new("identity", "refresh_tokens", $"user_id IN {People}"),
        new("identity", "otp_codes", $"user_id IN {People}"),
        new("identity", "user_consents", $"user_id IN {People}"),
        new("identity", "user_gym_memberships", $"UserId IN {People}"),
        new("identity", "users", $"Id IN {People}"),
    ];

    private static string Mentions(string column) =>
        $"EXISTS (SELECT 1 FROM #mentions m WHERE {column} LIKE '%' + m.Id + '%')";

    private static string Without(string list) =>
        $"{list} = COALESCE((SELECT '[' + STRING_AGG(CONVERT(nvarchar(max), '\"' + l.value + '\"'), ',') + ']' "
        + $"FROM OPENJSON({list}) l WHERE TRY_CONVERT(uniqueidentifier, l.value) NOT IN {People}), '[]')";

    private static StartOverStep[] Billing() =>
    [
        new("billing", "package_usage", $"SessionPackageId IN {Packages} OR SessionId IN {Sessions} OR TrainerId IN {People}"),
        new("billing", "package_interests", $"{MemberOrCoach} OR SourcePackageId IN {Packages}"),
        new("billing", "payments", PaidByOrFor),
        new("billing", "trainer_earnings_records", $"{MemberOrCoach} OR SessionId IN {Sessions}"),
        new("billing", "session_packages", $"Id IN {Packages}"),
        new("billing", "session_packages", $"SoldByTrainerId IN {People}", "SoldByTrainerId = NULL"),
    ];

    private static StartOverStep[] Scheduling() =>
    [
        new("scheduling", "session_voice_notes", $"SessionId IN {Sessions} OR {MemberOrCoach}"),
        new("scheduling", "session_exercise_logs", $"SessionId IN {Sessions}"),
        new("scheduling", "session_member_logs", $"SessionId IN {Sessions}"),
        new("scheduling", "session_trainer_logs", $"SessionId IN {Sessions}"),
        new("scheduling", "sessions", $"Id IN {Sessions}"),
        new("scheduling", "availability_slots", $"TrainerAvailabilityId IN (SELECT Id FROM [{{g}}_scheduling].trainer_availabilities WHERE TrainerId IN {People})"),
        new("scheduling", "blocked_dates", $"TrainerAvailabilityId IN (SELECT Id FROM [{{g}}_scheduling].trainer_availabilities WHERE TrainerId IN {People})"),
        new("scheduling", "trainer_availabilities", $"TrainerId IN {People}"),
    ];

    private static StartOverStep[] Gyms() =>
    [
        new("gyms", "check_ins", $"MemberId IN {People}"),
        new("gyms", "check_ins", $"StaffId IN {People}", "StaffId = NULL"),
        new("gyms", "class_bookings", $"MemberId IN {People} OR GymClassId IN (SELECT Id FROM [{{g}}_gyms].classes WHERE TrainerId IN {People})"),
        new("gyms", "classes", $"TrainerId IN {People}"),
        new("gyms", "member_notes", $"MemberId IN {People}"),
        new("gyms", "member_onboardings", $"MemberId IN {People}"),
        new("gyms", "gym_members", $"MemberId IN {People}"),
        new("gyms", "staff_roles", $"UserId IN {People}"),
        new("gyms", "trainer_rates", $"TrainerId IN {People}"),
        new("gyms", "gym_trainer_requests", $"TrainerId IN {People}"),
        new("gyms", "gyms", $"{Mentions("MemberIds")} OR {Mentions("TrainerIds")}", $"{Without("MemberIds")}, {Without("TrainerIds")}"),
    ];

    private static StartOverStep[] Training() =>
    [
        new("training", "log_sets", $"WorkoutLogId IN (SELECT Id FROM [{{g}}_training].workout_logs WHERE UserId IN {People})"),
        new("training", "workout_logs", $"UserId IN {People}"),
        new("training", "workout_assignments", $"ClientId IN {People} OR TrainerId IN {People}"),
        new("training", "remote_workout_configs", $"ClientId IN {People} OR TrainerId IN {People}"),
        new("training", "challenge_awards", $"TraineeId IN {People} OR TrainerId IN {People}"),
        new("training", "plan_workout_completions", $"TraineeId IN {People} OR PlanId IN (SELECT Id FROM [{{g}}_training].training_plans WHERE TrainerId IN {People})"),
        new("training", "plan_program_unlocks", $"TraineeId IN {People} OR TrainerId IN {People}"),
        new("training", "training_plans", $"TraineeId IN {People} OR TrainerId IN {People}"),
        new("training", "plan_templates", $"OwnerTrainerId IN {People}"),
        new("training", "program_weeks", $"ProgramId IN (SELECT Id FROM [{{g}}_training].programs WHERE TrainerId IN {People})"),
        new("training", "programs", $"TrainerId IN {People}"),
        new("training", "workout_exercises", $"WorkoutId IN (SELECT Id FROM [{{g}}_training].workouts WHERE TrainerId IN {People})"),
        new("training", "workouts", $"TrainerId IN {People}"),
        new("training", "exercises", $"CreatedBy IN {People} AND {NobodyUses("exercises.Id")}"),
        new("training", "exercises", $"CreatedBy IN {People}", "CreatedBy = NULL"),
    ];

    // The steps before it took theirs away, so whoever still names the exercise is somebody else.
    private static string NobodyUses(string exercise) =>
        $"NOT EXISTS (SELECT 1 FROM [{{g}}_training].log_sets x WHERE x.ExerciseId = {exercise}) "
        + $"AND NOT EXISTS (SELECT 1 FROM [{{g}}_training].workout_exercises x WHERE x.ExerciseId = {exercise}) "
        + $"AND NOT EXISTS (SELECT 1 FROM [{{g}}_scheduling].session_exercise_logs x WHERE x.ExerciseId = {exercise}) "
        + $"AND NOT EXISTS (SELECT 1 FROM [{{g}}_training].plan_templates x WHERE x.document LIKE '%' + CONVERT(nvarchar(36), {exercise}) + '%') "
        + $"AND NOT EXISTS (SELECT 1 FROM [{{g}}_training].training_plans x WHERE x.document LIKE '%' + CONVERT(nvarchar(36), {exercise}) + '%')";

    private static StartOverStep[] Progress() =>
    [
        new("progress", "success_stories", $"UserId IN {People}"),
        new("progress", "success_stories", $"TrainerId IN {People}", "TrainerId = NULL"),
        new("progress", "progress_photos", $"UserId IN {People}"),
        new("progress", "body_metric_entries", $"UserId IN {People}"),
        new("progress", "progress_goals", $"UserId IN {People}"),
        new("progress", "streaks", $"UserId IN {People}"),
    ];

    private static StartOverStep[] Nutrition() =>
    [
        new("nutrition", "meal_entries", $"FoodLogId IN (SELECT Id FROM [{{g}}_nutrition].food_logs WHERE UserId IN {People})"),
        new("nutrition", "food_logs", $"UserId IN {People}"),
        new("nutrition", "water_entries", $"WaterLogId IN (SELECT Id FROM [{{g}}_nutrition].water_logs WHERE UserId IN {People})"),
        new("nutrition", "water_logs", $"UserId IN {People}"),
        new("nutrition", "meal_plan_days", $"MealPlanId IN (SELECT Id FROM [{{g}}_nutrition].meal_plans WHERE ClientId IN {People} OR TrainerId IN {People})"),
        new("nutrition", "meal_plans", $"ClientId IN {People} OR TrainerId IN {People}"),
    ];

    private static StartOverStep[] Communication() =>
    [
        new("communication", "messages", $"SenderId IN {People} OR ConversationId IN (SELECT Id FROM [{{g}}_communication].conversations WHERE {Mentions("participant_ids")})"),
        new("communication", "conversations", Mentions("participant_ids")),
        new("communication", "notifications", $"UserId IN {People} OR {Mentions("data")}"),
        new("communication", "notification_preferences", $"UserId IN {People}"),
        new("communication", "user_device_tokens", $"UserId IN {People}"),
    ];

    private static StartOverStep[] Gamification() =>
    [
        new("gamification", "leaderboard_entries", $"MemberId IN {People}"),
        new("gamification", "leaderboard_opt_outs", $"UserId IN {People}"),
        new("gamification", "trainer_ratings", $"ClientId IN {People} OR TrainerId IN {People} OR SessionId IN {Sessions}"),
        new("gamification", "trainer_monthly_scores", $"TrainerId IN {People}"),
        new("gamification", "testimonials", $"ProfileId IN (SELECT Id FROM [{{g}}_gamification].trainer_public_profiles WHERE TrainerId IN {People})"),
        new("gamification", "trainer_public_profiles", $"TrainerId IN {People}"),
    ];

    // Events about them that are still waiting would write about people who are no longer there.
    private static StartOverStep[] Outbox(string module)
    {
        var messages = module == "identity" ? "[identity].outbox_messages" : "[{g}_outbox].outbox_messages";
        return
        [
            new(module, "outbox_message_consumers", $"OutboxMessageId IN (SELECT Id FROM {messages} WHERE {Mentions("Content")})"),
            new(module, "outbox_messages", Mentions("Content")),
        ];
    }
}
