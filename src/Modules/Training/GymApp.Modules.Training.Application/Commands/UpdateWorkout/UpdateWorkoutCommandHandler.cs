using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Training.Application.DTOs;
using GymApp.Modules.Training.Domain.Entities;
using GymApp.Modules.Training.Domain.Errors;
using GymApp.Modules.Training.Domain.Repositories;
using GymApp.Modules.Training.Application.Abstractions;
using GymApp.Modules.Training.Domain.ValueObjects;

namespace GymApp.Modules.Training.Application.Commands.UpdateWorkout;

internal sealed class UpdateWorkoutCommandHandler : ICommandHandler<UpdateWorkoutCommand>
{
    private readonly IWorkoutRepository _workoutRepository;
    private readonly ITrainingUnitOfWork _unitOfWork;

    public UpdateWorkoutCommandHandler(
        IWorkoutRepository workoutRepository,
        ITrainingUnitOfWork unitOfWork)
    {
        _workoutRepository = workoutRepository;
        _unitOfWork = unitOfWork;
    }

    public async Task<Result> Handle(UpdateWorkoutCommand request, CancellationToken cancellationToken)
    {
        var workout = await _workoutRepository.GetByIdAsync(request.WorkoutId, cancellationToken);

        var editable = EnsureEditable(workout, request.CallerId);
        if (editable.IsFailure)
            return editable;

        workout!.Update(new WorkoutDetails
        {
            Name = request.Name ?? workout.Name,
            NameAr = request.NameAr ?? workout.NameAr,
            Description = request.Description ?? workout.Description,
            EstimatedDurationMinutes = request.EstimatedDuration ?? workout.EstimatedDurationMinutes,
            // The request has no muscles to change; the ones chosen when it was made stay.
            TargetMuscleGroups = workout.TargetMuscleGroups.ToList()
        });

        if (request.Exercises is not null)
            ReplaceExercises(workout, request.Exercises);

        _workoutRepository.Update(workout);
        await _unitOfWork.SaveChangesAsync(cancellationToken);

        return Result.Success();
    }

    /// <summary>The workout exists and, when a caller is given, that caller is the coach who made it.</summary>
    private static Result EnsureEditable(Workout? workout, Guid? callerId)
    {
        if (workout is null)
            return Result.Failure(TrainingErrors.WorkoutNotFound);

        return callerId.HasValue && workout.TrainerId != callerId.Value
            ? Result.Failure(TrainingErrors.WorkoutForbidden)
            : Result.Success();
    }

    private static void ReplaceExercises(Workout workout, IEnumerable<WorkoutExerciseDto> exercises)
    {
        var existingExerciseIds = workout.WorkoutExercises.Select(e => e.Id).ToList();
        foreach (var id in existingExerciseIds)
            workout.RemoveExercise(id);

        foreach (var exercise in exercises)
        {
            workout.AddExercise(new WorkoutExerciseDetails
            {
                ExerciseId = exercise.ExerciseId,
                Sets = exercise.Sets,
                Reps = exercise.Reps,
                Weight = exercise.Weight,
                DurationSeconds = exercise.DurationSeconds,
                RestSeconds = exercise.RestSeconds,
                Notes = exercise.Notes,
                SupersetGroupId = exercise.SupersetGroupId
            });
        }
    }
}
