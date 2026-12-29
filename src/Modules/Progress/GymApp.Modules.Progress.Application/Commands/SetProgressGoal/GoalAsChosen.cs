using GymApp.Modules.Progress.Domain.Entities;
using GymApp.Modules.Progress.Domain.Enums;

namespace GymApp.Modules.Progress.Application.Commands.SetProgressGoal;

/// <summary>What the member chose; a change in any of it is news to their coach.</summary>
internal sealed record GoalAsChosen(ProgressGoalType Goal, decimal? TargetWeight, GoalAsChosen.Occasion For)
{
    public static GoalAsChosen? Of(ProgressGoal? goal) =>
        goal is null ? null : new(goal.Goal, goal.TargetWeight, new Occasion(goal.EventType, goal.EventDate));

    internal sealed record Occasion(GoalEventType? What, DateOnly? When);
}
