using GymApp.Common.Application.Errors;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Gamification.Domain.Errors;

namespace GymApp.Modules.Gamification.Application.Commands.SubmitTrainerRating;

/// <summary>
/// Who may rate a coach: a member of a gym that uses ratings, who has (or had) a package with
/// that coach. Without the second check anyone signed in could move any coach's average.
/// </summary>
internal sealed class RatingGate
{
    private const string FeatureCode = "trainer_ratings";

    private readonly IGymPlanService _gymPlanService;
    private readonly ITrainerAssignmentLookup _assignments;

    public RatingGate(IGymPlanService gymPlanService, ITrainerAssignmentLookup assignments)
    {
        _gymPlanService = gymPlanService;
        _assignments = assignments;
    }

    public async Task<Error> CheckAsync(SubmitTrainerRatingCommand request, CancellationToken cancellationToken)
    {
        if (!await _gymPlanService.IsFeatureEnabledAsync(request.GymId, FeatureCode, cancellationToken))
        {
            var currentPlan = await _gymPlanService.GetPlanCodeAsync(request.GymId, cancellationToken);
            return PlanErrors.FeatureNotAvailable(FeatureCode, currentPlan, "Pro");
        }

        return await _assignments.IsClientOfTrainerAsync(request.TrainerId, request.GymId, request.ClientId, cancellationToken)
            ? Error.None
            : GamificationErrors.NotClientOfTrainer;
    }
}
