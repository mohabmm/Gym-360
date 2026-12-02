using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Training.Domain.Entities;
using GymApp.Modules.Training.Domain.Enums;
using GymApp.Modules.Training.Domain.Errors;
using GymApp.Modules.Training.Domain.Repositories;
using GymApp.Modules.Training.Domain.ValueObjects;

namespace GymApp.Modules.Training.Application.TrainingPlans;

/// <summary>Who is acting: the user, the gym from the token, and whether they are its owner or a manager.</summary>
public sealed record PlanActor(Guid GymId, Guid UserId, bool IsGymManager = false)
{
    public TemplateUser AsTemplateUser => new(GymId, UserId, IsGymManager);
}

/// <summary>Feature gate and "is this trainee my client" checks shared by every plan handler.</summary>
internal sealed class PlanAccess
{
    private readonly IFeatureFlagService _featureFlags;
    private readonly ITrainerAssignmentLookup _assignments;
    private readonly IPlanProgramUnlockRepository _unlocks;

    public PlanAccess(IFeatureFlagService featureFlags, ITrainerAssignmentLookup assignments, IPlanProgramUnlockRepository unlocks)
    {
        _featureFlags = featureFlags;
        _assignments = assignments;
        _unlocks = unlocks;
    }

    /// <summary><c>FEATURE_DISABLED:pt.starter_plan</c> when the gym does not use starter plans.</summary>
    public async Task<Result> EnsureStarterPlanEnabledAsync(Guid gymId, CancellationToken cancellationToken) =>
        await _featureFlags.IsEnabledAsync(gymId, FeatureKeys.PtStarterPlan, cancellationToken)
            ? Result.Success()
            : Result.Failure(FeatureFlagErrors.FeatureDisabled(FeatureKeys.PtStarterPlan));

    /// <summary>
    /// The limit for a new plan of this coach–member pair.
    /// pt.starter_plan on: <see cref="TrainingPlanLimit.Starter"/> until the staff unlock this pair,
    /// then one week or 30 days as the staff chose (<paramref name="length"/> is ignored).
    /// pt.starter_plan off: the plan length the coach chose (one week when null), if the gym has it
    /// switched on (see <see cref="GetAllowedLengthsAsync"/>). See <see cref="PlanLimitPolicy"/>.
    /// </summary>
    public async Task<Result<TrainingPlanLimit>> GetPlanLimitAsync(CoachTrainee pair, PlanLength? length, CancellationToken cancellationToken)
    {
        if ((await EnsureStarterPlanEnabledAsync(pair.GymId, cancellationToken)).IsSuccess)
        {
            var open = await _unlocks.GetOpenLengthAsync(pair, cancellationToken);
            return Result.Success(open is { } unlocked ? PlanLimitRules.For(unlocked) : TrainingPlanLimit.Starter);
        }
        var chosen = length ?? PlanLength.OneWeek;
        var allowed = await GetAllowedLengthsAsync(pair.GymId, cancellationToken);
        return allowed.Contains(chosen)
            ? Result.Success(PlanLimitRules.For(chosen))
            : Result.Failure<TrainingPlanLimit>(TrainingPlanErrors.PlanLengthNotEnabled(chosen));
    }

    /// <summary>
    /// Plan lengths the coach may pick, shortest first: one week always; 3 days with
    /// pt.plan_three_days; 4 weeks with pt.plan_four_weeks. Not used while pt.starter_plan is on.
    /// </summary>
    public async Task<IReadOnlyList<PlanLength>> GetAllowedLengthsAsync(Guid gymId, CancellationToken cancellationToken)
    {
        var lengths = new List<PlanLength>();
        if (await _featureFlags.IsEnabledAsync(gymId, FeatureKeys.PtPlanThreeDays, cancellationToken))
            lengths.Add(PlanLength.ThreeDays);
        lengths.Add(PlanLength.OneWeek);
        if (await _featureFlags.IsEnabledAsync(gymId, FeatureKeys.PtPlanFourWeeks, cancellationToken))
            lengths.Add(PlanLength.FourWeeks);
        return lengths;
    }

    /// <summary>The unlocked program uses up the staff's unlock; saved with the plan.</summary>
    public async Task UseUnlockAsync(CoachTrainee pair, CancellationToken cancellationToken) =>
        (await _unlocks.GetAsync(pair, cancellationToken))?.Lock(pair.TrainerId);

    /// <summary>The coach has an active package (free sessions included) with the member.</summary>
    public async Task<bool> HasPackageAsync(CoachTrainee pair, CancellationToken cancellationToken) =>
        (await _assignments.GetClientsForTrainerAsync(pair.TrainerId, pair.GymId, cancellationToken)).Contains(pair.TraineeId);

    /// <summary><c>FEATURE_DISABLED:pt.training_plan</c> when the gym has plans switched off.</summary>
    public async Task<Result> EnsureEnabledAsync(Guid gymId, CancellationToken cancellationToken) =>
        await _featureFlags.IsEnabledAsync(gymId, FeatureKeys.PtTrainingPlan, cancellationToken)
            ? Result.Success()
            : Result.Failure(FeatureFlagErrors.FeatureDisabled(FeatureKeys.PtTrainingPlan));

    /// <summary>
    /// <c>FEATURE_DISABLED:pt.plan_assignment</c> when members do not get plans in this gym: plans
    /// are then the coach's own library (templates and ready programs for session exercises).
    /// </summary>
    public async Task<Result> EnsureAssignmentEnabledAsync(Guid gymId, CancellationToken cancellationToken) =>
        await _featureFlags.IsEnabledAsync(gymId, FeatureKeys.PtPlanAssignment, cancellationToken)
            ? Result.Success()
            : Result.Failure(FeatureFlagErrors.FeatureDisabled(FeatureKeys.PtPlanAssignment));

    /// <summary>
    /// A coach works with a trainee who has an active package with them — free sessions included.
    /// The coach who assigned a plan keeps access to it.
    /// </summary>
    public async Task<bool> IsCoachOfAsync(PlanActor actor, Guid traineeId, CancellationToken cancellationToken)
    {
        var clients = await _assignments.GetClientsForTrainerAsync(actor.UserId, actor.GymId, cancellationToken);
        return clients.Contains(traineeId);
    }

    public async Task<bool> CanManageAsync(PlanActor actor, TrainingPlan plan, CancellationToken cancellationToken) =>
        plan.TrainerId == actor.UserId || await IsCoachOfAsync(actor, plan.TraineeId, cancellationToken);

    /// <summary>The trainee, their coach, or the gym's owner/manager can read a plan.</summary>
    public async Task<bool> CanReadAsync(PlanActor actor, TrainingPlan plan, CancellationToken cancellationToken) =>
        plan.TraineeId == actor.UserId || actor.IsGymManager || await CanManageAsync(actor, plan, cancellationToken);

    public static Result<T> Forbidden<T>() => Result.Failure<T>(TrainingPlanErrors.PlanForbidden);

    public static bool CanEdit(PlanTemplate template, PlanActor actor) =>
        template.CanBeEditedBy(actor.AsTemplateUser);
}
