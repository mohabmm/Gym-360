using GymApp.Modules.Progress.Domain.Entities;
using GymApp.Modules.Progress.Domain.Enums;

namespace GymApp.Modules.Progress.Application.Commands.SetProgressGoal;

/// <summary>What the member chose; a change in any of it is news to their coach.</summary>
internal sealed record GoalAsChosen(ProgressGoalType Goal, decimal? TargetWeight, GoalEventType? Event, DateOnly? Date)
{
    public static GoalAsChosen? Of(ProgressGoal? goal) =>
        goal is null ? null : new(goal.Goal, goal.TargetWeight, goal.EventType, goal.EventDate);
}
