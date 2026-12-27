using GymApp.Common.Application.Abstractions;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Domain;
using GymApp.Modules.Progress.Application.Queries.Shared;
using GymApp.Modules.Progress.Domain.Entities;

namespace GymApp.Modules.Progress.Application.Commands.SetProgressGoal;

/// <summary>
/// pt.goal_roadmap on a goal change: refuses the event/range while the flag is off, then applies
/// them (dates are checked against today). A request without a roadmap is always fine.
/// </summary>
internal sealed class GoalRoadmapWriter
{
    private readonly IFeatureFlagService _featureFlags;
    private readonly IDateTimeProvider _clock;

    public GoalRoadmapWriter(IFeatureFlagService featureFlags, IDateTimeProvider clock)
    {
        _featureFlags = featureFlags;
        _clock = clock;
    }

    public async Task<Result> CheckAllowedAsync(SetProgressGoalCommand request, CancellationToken cancellationToken)
    {
        if (request.Roadmap is null)
            return Result.Success();
        var enabled = await _featureFlags.IsEnabledAsync(request.GymId, FeatureKeys.PtGoalRoadmap, cancellationToken);
        return enabled ? Result.Success() : Result.Failure(FeatureFlagErrors.FeatureDisabled(FeatureKeys.PtGoalRoadmap));
    }

    public Result Apply(ProgressGoal goal, SetProgressGoalCommand request) =>
        request.Roadmap is null
            ? Result.Success()
            : GoalRoadmapApplier.Apply(goal, request.Roadmap, request.TrainerId, ProgressCalendar.DateOf(_clock.UtcNow));
}
