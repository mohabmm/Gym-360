using GymApp.Common.Application.Messaging;
using GymApp.Modules.Progress.Application.DTOs;

namespace GymApp.Modules.Progress.Application.Commands.SetProgressGoal;

/// <summary>
/// Sets the member's goal. TrainerId set = a coach setting it for a client.
/// <see cref="Roadmap"/> (pt.goal_roadmap) is optional: null leaves the event and expected change as
/// they are.
/// </summary>
public sealed record SetProgressGoalCommand(
    Guid MemberId,
    Guid GymId,
    Guid? TrainerId,
    string Goal,
    decimal? TargetWeight,
    GoalRoadmapInput? Roadmap = null) : ICommand<ProgressGoalDto>;

/// <summary>
/// pt.goal_roadmap. EventType null clears the event; otherwise EventDate is required.
/// Expected kg: coach only. Both null = clear (coach) or leave unchanged (member); both set = the range.
/// </summary>
public sealed record GoalRoadmapInput(
    string? EventType,
    DateOnly? EventDate,
    string? EventLabel,
    decimal? ExpectedMinKg,
    decimal? ExpectedMaxKg);
