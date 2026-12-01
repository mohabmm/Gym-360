using GymApp.Modules.Training.Application.TrainingPlans.Workouts;
using GymApp.Modules.Training.Domain.Entities;
using GymApp.Modules.Training.Domain.Enums;
using GymApp.Modules.Training.Domain.ValueObjects;

namespace GymApp.Modules.Training.Application.TrainingPlans.Starter;

/// <summary>pt.starter_plan: the limited-plan and unlock rows the coach and the desk see.</summary>
internal static class StarterStatus
{
    public static LimitedPlanStatusDto? Of(TrainingPlan? plan) =>
        plan is { Limit: not TrainingPlanLimit.None, EndsOn: { } endsOn }
            ? new LimitedPlanStatusDto(plan.Id, plan.Limit.ToString(), plan.StartDate, endsOn, plan.HasEndedOn(TrainingCalendar.Today()))
            : null;

    /// <param name="lengths">The plan lengths the coach may pick; empty while pt.starter_plan is on.</param>
    public static CoachPlanAccessDto Access(TrainingPlanLimit limit, TrainingPlan? active, IReadOnlyList<PlanLength> lengths) =>
        new(limit.ToString(), Of(active))
        {
            LengthDays = PlanLimitRules.LengthDays(limit),
            MaxWeeks = PlanLimitRules.MaxWeeks(limit),
            MaxDaysPerWeek = PlanLimitRules.MaxDaysPerWeek(limit),
            AllowedLengths = lengths.Select(l => l.ToString()).ToList(),
        };

    public static ProgramUnlockDto Row(Guid trainerId, string trainerName, PlanProgramUnlock? unlock, TrainingPlan? active) => new(
        trainerId,
        trainerName,
        unlock?.IsUnlocked ?? false,
        (unlock?.Length ?? UnlockLength.OneWeek).ToString(),
        unlock?.LockedAt ?? unlock?.UnlockedAt,
        active?.TrainerId == trainerId && IsStarterFlow(active.Limit) ? Of(active) : null);

    /// The desk's card knows only pt.starter_plan limits; plans of a chosen length are not shown there.
    private static bool IsStarterFlow(TrainingPlanLimit limit) =>
        limit is TrainingPlanLimit.Starter or TrainingPlanLimit.OneWeek or TrainingPlanLimit.ThirtyDays;
}
