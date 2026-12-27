using GymApp.Common.Application.Abstractions;
using GymApp.Common.Application.Time;
using GymApp.Modules.Training.Domain.Entities;
using GymApp.Modules.Training.Domain.Enums;
using GymApp.Modules.Training.Infrastructure.Data;
using Microsoft.Extensions.DependencyInjection;
using System.Net;
using System.Net.Http.Json;
using GymApp.Tests.Integration.Abstractions;

namespace GymApp.Tests.Integration.Training;

public sealed class TrainingIntegrationTests : BaseIntegrationTest
{
    public TrainingIntegrationTests(IntegrationTestWebAppFactory factory)
        : base(factory) { }

    #region Exercises

    [Fact]
    public async Task GetExercises_Authenticated_ReturnsOk()
    {
        // Arrange
        var client = CreateTraineeClient();

        // Act
        var response = await client.GetAsync("api/v1/training/exercises?page=1&pageSize=10");

        // Assert
        response.StatusCode.Should().Be(HttpStatusCode.OK);
    }

    [Fact]
    public async Task GetExercises_Unauthenticated_ReturnsUnauthorized()
    {
        // Act
        var response = await HttpClient.GetAsync("api/v1/training/exercises?page=1&pageSize=10");

        // Assert
        response.StatusCode.Should().Be(HttpStatusCode.Unauthorized);
    }

    [Fact]
    public async Task GetExercises_WithFilters_ReturnsOk()
    {
        // Arrange
        var client = CreateTrainerClient();

        // Act
        var response = await client.GetAsync(
            "api/v1/training/exercises?muscleGroup=Chest&equipment=Barbell&page=1&pageSize=20");

        // Assert
        response.StatusCode.Should().Be(HttpStatusCode.OK);
    }

    #endregion

    #region Workouts

    [Fact]
    public async Task CreateWorkout_Unauthenticated_ReturnsUnauthorized()
    {
        // Arrange
        var request = new
        {
            TrainerId = Guid.NewGuid(),
            GymId = Guid.NewGuid(),
            Name = "Unauthorized Workout",
            Exercises = Array.Empty<object>(),
            IsTemplate = false
        };

        // Act
        var response = await HttpClient.PostAsJsonAsync("api/v1/training/workouts", request);

        // Assert
        response.StatusCode.Should().Be(HttpStatusCode.Unauthorized);
    }

    #endregion

    #region Workout Logging

    private const string Logs = "api/v1/training/workout-logs";

    private static HttpClient InGym(HttpClient client, Guid gymId)
    {
        client.DefaultRequestHeaders.Add("X-Gym-Id", gymId.ToString());
        return client;
    }

    [Fact]
    public async Task A_double_tap_logs_the_workout_once_and_only_its_owner_finds_it()
    {
        var gymId = Guid.NewGuid();
        var coach = InGym(CreateTrainerClient(gymId: gymId), gymId);
        var today = GymCalendar.LocalDate(DateTime.UtcNow);
        var log = new
        {
            WorkoutId = Guid.NewGuid(), Date = today, StartedAt = DateTime.UtcNow.AddHours(-1), CompletedAt = DateTime.UtcNow, DurationMinutes = 60,
            Sets = new[]
            {
                new { ExerciseId = Guid.NewGuid(), SetNumber = 2, Reps = 8, Weight = 50m, WeightUnit = "Kg", IsCompleted = true },
                new { ExerciseId = Guid.NewGuid(), SetNumber = 1, Reps = 12, Weight = 40m, WeightUnit = "Kg", IsCompleted = true },
            },
        };

        var first = await coach.CreateAsync(Logs, log);
        var second = await coach.CreateAsync(Logs, log);

        second.GetGuid().Should().Be(first.GetGuid());
        var found = await coach.ReadAsync(Logs);
        found.Column<Guid>("id").Should().Equal(first.GetGuid());
        found[0].GetProperty("sets").Column<int>("reps").Should().Equal(12, 8);
        (await coach.ReadAsync($"{Logs}?from={today.AddDays(-9):yyyy-MM-dd}&to={today.AddDays(-1):yyyy-MM-dd}")).GetArrayLength().Should().Be(0);
        (await InGym(CreateTrainerClient(gymId: gymId), gymId).ReadAsync(Logs)).GetArrayLength().Should().Be(0);
    }

    #endregion

    // The desk's "may give a 30-day program" row names the member; it stayed after their account was deleted.
    [Fact]
    public async Task Deleting_an_account_leaves_no_program_permission_with_the_persons_name_on_it()
    {
        Guid member = Guid.NewGuid(), other = Guid.NewGuid();
        var db = GetService<TrainingDbContext>();
        foreach (var trainee in new[] { member, other })
            db.PlanProgramUnlocks.Add(PlanProgramUnlock.Grant(new CoachTrainee(Guid.NewGuid(), Guid.NewGuid(), trainee), UnlockLength.ThirtyDays, Guid.NewGuid()));
        await db.SaveChangesAsync();

        await Scope.ServiceProvider.GetServices<IUserDataEraser>().Single(e => e.ModuleName == "Training").EraseAsync(member);

        db.PlanProgramUnlocks.Where(u => u.TraineeId == member || u.TraineeId == other)
            .Select(u => u.TraineeId).Should().Equal(other);
    }
}
