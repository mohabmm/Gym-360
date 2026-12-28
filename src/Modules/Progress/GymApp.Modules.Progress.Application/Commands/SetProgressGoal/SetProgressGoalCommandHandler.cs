using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Progress.Application.Abstractions;
using GymApp.Modules.Progress.Application.DTOs;
using GymApp.Modules.Progress.Application.Mappers;
using GymApp.Modules.Progress.Application.Services;
using GymApp.Modules.Progress.Domain;
using GymApp.Modules.Progress.Domain.Entities;
using GymApp.Modules.Progress.Domain.Enums;
using GymApp.Modules.Progress.Domain.Repositories;

namespace GymApp.Modules.Progress.Application.Commands.SetProgressGoal;

internal sealed class SetProgressGoalCommandHandler : ICommandHandler<SetProgressGoalCommand, ProgressGoalDto>
{
    private readonly IProgressGoalRepository _goals;
    private readonly IProgressUnitOfWork _unitOfWork;
    private readonly IGymPlanService _planService;
    private readonly ITrainerAssignmentLookup _assignments;
    private readonly GoalRoadmapWriter _roadmap;

    public SetProgressGoalCommandHandler(
        IProgressGoalRepository goals,
        IProgressUnitOfWork unitOfWork,
        IGymPlanService planService,
        ITrainerAssignmentLookup assignments,
        GoalRoadmapWriter roadmap)
    {
        _goals = goals;
        _unitOfWork = unitOfWork;
        _planService = planService;
        _assignments = assignments;
        _roadmap = roadmap;
    }

    public async Task<Result<ProgressGoalDto>> Handle(SetProgressGoalCommand request, CancellationToken cancellationToken)
    {
        var goalType = await ValidateAsync(request, cancellationToken);
        if (goalType.IsFailure)
            return Result.Failure<ProgressGoalDto>(goalType.Error);

        var saved = await SaveGoalAsync(request, goalType.Value, cancellationToken);
        if (saved.IsFailure)
            return Result.Failure<ProgressGoalDto>(saved.Error);

        await _unitOfWork.SaveChangesAsync(cancellationToken);
        return Result.Success(ProgressMapper.ToDto(saved.Value));
    }

    /// <summary>Access, a known goal, and (when sent) the roadmap flag.</summary>
    private async Task<Result<ProgressGoalType>> ValidateAsync(SetProgressGoalCommand request, CancellationToken cancellationToken)
    {
        var subject = new ProgressSubject(request.MemberId, request.GymId, request.TrainerId);
        var denied = await ProgressAccess.CheckAsync(_planService, _assignments, subject, cancellationToken);
        if (denied != Error.None)
            return Result.Failure<ProgressGoalType>(denied);

        if (!Enum.TryParse<ProgressGoalType>(request.Goal, true, out var goalType) || !Enum.IsDefined(goalType))
            return Result.Failure<ProgressGoalType>(ProgressErrors.InvalidGoal);

        var allowed = await _roadmap.CheckAllowedAsync(request, cancellationToken);
        return allowed.IsSuccess ? Result.Success(goalType) : Result.Failure<ProgressGoalType>(allowed.Error);
    }

    /// <summary>Creates or changes the goal, then applies the roadmap; nothing is saved yet.</summary>
    private async Task<Result<ProgressGoal>> SaveGoalAsync(
        SetProgressGoalCommand request, ProgressGoalType goalType, CancellationToken cancellationToken)
    {
        var choice = new ProgressGoalChoice(goalType, request.TargetWeight, request.TrainerId ?? request.MemberId);
        var existing = await _goals.GetAsync(request.MemberId, request.GymId, cancellationToken);
        var before = GoalAsChosen.Of(existing);
        var saved = existing is null
            ? await AddAsync(request, choice, cancellationToken)
            : Apply(existing, choice);
        if (saved.IsFailure)
            return saved;

        var roadmap = _roadmap.Apply(saved.Value, request);
        if (roadmap.IsFailure)
            return Result.Failure<ProgressGoal>(roadmap.Error);

        if (request.TrainerId is null && GoalAsChosen.Of(saved.Value) != before)
            saved.Value.MemberChangedIt();
        return saved;
    }

    private async Task<Result<ProgressGoal>> AddAsync(
        SetProgressGoalCommand request, ProgressGoalChoice choice, CancellationToken cancellationToken)
    {
        var created = ProgressGoal.Create(request.MemberId, request.GymId, choice);
        if (created.IsSuccess)
            await _goals.AddAsync(created.Value, cancellationToken);
        return created;
    }

    private static Result<ProgressGoal> Apply(ProgressGoal goal, ProgressGoalChoice choice)
    {
        var changed = goal.Change(choice);
        return changed.IsSuccess ? Result.Success(goal) : Result.Failure<ProgressGoal>(changed.Error);
    }
}
