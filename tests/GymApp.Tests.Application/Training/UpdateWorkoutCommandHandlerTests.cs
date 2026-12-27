using GymApp.Common.Domain;
using GymApp.Modules.Training.Application.Abstractions;
using GymApp.Modules.Training.Application.Commands.UpdateWorkout;
using GymApp.Modules.Training.Application.DTOs;
using GymApp.Modules.Training.Domain.Entities;
using GymApp.Modules.Training.Domain.Enums;
using GymApp.Modules.Training.Domain.Errors;
using GymApp.Modules.Training.Domain.Repositories;
using GymApp.Modules.Training.Domain.ValueObjects;

namespace GymApp.Tests.Application.Training;

/// <summary>A coach edits a workout of his: only what he sends changes.</summary>
public sealed class UpdateWorkoutCommandHandlerTests
{
    private readonly Guid _coach = Guid.NewGuid();
    private readonly IWorkoutRepository _workouts = Substitute.For<IWorkoutRepository>();
    private readonly ITrainingUnitOfWork _unitOfWork = Substitute.For<ITrainingUnitOfWork>();
    private readonly Workout _legs;
    private readonly UpdateWorkoutCommand _nothing;

    public UpdateWorkoutCommandHandlerTests()
    {
        _legs = Workout.Create(_coach, Guid.NewGuid(), new WorkoutDetails
        {
            Name = "Leg day", NameAr = "يوم رجل", Description = "Heavy", EstimatedDurationMinutes = 60,
            TargetMuscleGroups = [MuscleGroup.Legs, MuscleGroup.Glutes],
        });
        _legs.AddExercise(new WorkoutExerciseDetails { ExerciseId = Guid.NewGuid(), Sets = 3, Reps = "10" });
        _workouts.GetByIdAsync(_legs.Id, Arg.Any<CancellationToken>()).Returns(_legs);
        _nothing = new UpdateWorkoutCommand(_legs.Id, null, null, null, null, null, _coach);
    }

    private Task<Result> Update(UpdateWorkoutCommand command) =>
        new UpdateWorkoutCommandHandler(_workouts, _unitOfWork).Handle(command, default);

    // Renaming a workout used to wipe its description, its length and the muscles it trains, so it
    // also disappeared from the "legs" filter.
    [Fact]
    public async Task Renaming_keeps_everything_else()
    {
        (await Update(_nothing with { Name = "Leg day A" })).IsSuccess.Should().BeTrue();

        _legs.Should().BeEquivalentTo(new { Name = "Leg day A", NameAr = "يوم رجل", Description = "Heavy", EstimatedDurationMinutes = 60 });
        _legs.TargetMuscleGroups.Should().Equal(MuscleGroup.Legs, MuscleGroup.Glutes);
        _legs.WorkoutExercises.Should().ContainSingle();
        _workouts.Received(1).Update(_legs);
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task New_exercises_replace_the_old_ones()
    {
        var squat = Guid.NewGuid();
        var lunge = Guid.NewGuid();

        await Update(_nothing with { Exercises = [Prescribed(squat), Prescribed(lunge)], Description = "", EstimatedDuration = 45 });

        _legs.WorkoutExercises.Select(e => e.ExerciseId).Should().Equal(squat, lunge);
        _legs.Description.Should().BeEmpty("an emptied description is a change");
        _legs.EstimatedDurationMinutes.Should().Be(45);
    }

    [Fact]
    public async Task Another_coachs_workout_is_not_touched()
    {
        (await Update(_nothing with { Name = "Mine", CallerId = Guid.NewGuid() })).Error.Should().Be(TrainingErrors.WorkoutForbidden);

        _legs.Name.Should().Be("Leg day");
        await _unitOfWork.DidNotReceiveWithAnyArgs().SaveChangesAsync(default);
    }

    private static WorkoutExerciseDto Prescribed(Guid exercise) => new(exercise, 3, "10", null, null, 60, null, null);
}
