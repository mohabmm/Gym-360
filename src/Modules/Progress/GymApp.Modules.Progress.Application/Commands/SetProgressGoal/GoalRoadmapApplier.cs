using GymApp.Common.Domain;
using GymApp.Modules.Progress.Domain;
using GymApp.Modules.Progress.Domain.Entities;
using GymApp.Modules.Progress.Domain.Enums;
using GymApp.Modules.Progress.Domain.ValueObjects;

namespace GymApp.Modules.Progress.Application.Commands.SetProgressGoal;

/// <summary>pt.goal_roadmap: applies the event and (coach only) the expected change to a goal.</summary>
internal static class GoalRoadmapApplier
{
    public static Result Apply(ProgressGoal goal, GoalRoadmapInput input, Guid? trainerId, DateOnly today)
    {
        var goalEvent = ParseEvent(input, today);
        if (goalEvent.IsFailure)
            return goalEvent;

        var expected = ParseExpected(input, trainerId);
        if (expected.IsFailure)
            return expected;

        goal.SetEvent(goalEvent.Value);
        if (trainerId is { } coachId)
            goal.SetExpectedChange(expected.Value, coachId);
        return Result.Success();
    }

    private static Result<GoalEvent?> ParseEvent(GoalRoadmapInput input, DateOnly today)
    {
        if (input.EventType is null)
            return Result.Success<GoalEvent?>(null);

        if (!Enum.TryParse<GoalEventType>(input.EventType, true, out var type) || input.EventDate is not { } date)
            return Result.Failure<GoalEvent?>(input.EventDate is null ? ProgressErrors.InvalidGoalEventDate : ProgressErrors.InvalidGoalEvent);

        var created = GoalEvent.Create(type, date, input.EventLabel, today);
        return created.IsSuccess ? Result.Success<GoalEvent?>(created.Value) : Result.Failure<GoalEvent?>(created.Error);
    }

    private static Result<ExpectedChange?> ParseExpected(GoalRoadmapInput input, Guid? trainerId)
    {
        var none = input is { ExpectedMinKg: null, ExpectedMaxKg: null };
        if (none)
            return Result.Success<ExpectedChange?>(null);

        if (trainerId is null)
            return Result.Failure<ExpectedChange?>(ProgressErrors.ExpectedChangeCoachOnly);

        if (input is not { ExpectedMinKg: { } min, ExpectedMaxKg: { } max })
            return Result.Failure<ExpectedChange?>(ProgressErrors.InvalidExpectedChange);

        var created = ExpectedChange.Create(min, max);
        return created.IsSuccess ? Result.Success<ExpectedChange?>(created.Value) : Result.Failure<ExpectedChange?>(created.Error);
    }
}
