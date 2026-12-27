using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Tests.Integration.Abstractions;

namespace GymApp.Tests.Integration.Training;

/// <summary>
/// A coach's own workouts, end to end: made, changed, kept as a template and given to a client.
/// </summary>
public sealed class CoachWorkoutsIntegrationTests : BaseIntegrationTest
{
    private const string Workouts = "api/v1/training/workouts";

    private readonly Guid _gym = Guid.NewGuid();
    private readonly Guid _coach = Guid.NewGuid();
    private readonly HttpClient _coachApp;

    public CoachWorkoutsIntegrationTests(IntegrationTestWebAppFactory factory)
        : base(factory) => _coachApp = CreateTrainerClient(_coach, _gym);

    private static object Exercise(Guid id, int sets, string reps, decimal? weight = null) =>
        new { ExerciseId = id, Sets = sets, Reps = reps, Weight = weight, RestSeconds = 60 };

    private static async Task<JsonElement> DataAsync(HttpResponseMessage response)
    {
        var body = await response.Content.ReadAsStringAsync();
        response.IsSuccessStatusCode.Should().BeTrue($"{(int)response.StatusCode}: {body}");
        return JsonDocument.Parse(body).RootElement.GetProperty("data");
    }

    private async Task<Guid> CreateWorkoutAsync(string name, params object[] exercises) =>
        (await DataAsync(await _coachApp.PostAsJsonAsync(Workouts, new
        {
            GymId = _gym, Name = name, NameAr = "تمرين", Description = "Slow", Exercises = exercises, EstimatedDuration = 45, IsTemplate = false,
        }))).GetGuid();

    private async Task<JsonElement> OpenAsync(Guid workoutId) => await DataAsync(await _coachApp.GetAsync($"{Workouts}/{workoutId}"));

    [Fact]
    public async Task A_coach_changes_the_exercises_of_a_workout_and_finds_the_new_ones()
    {
        Guid squat = Guid.NewGuid(), press = Guid.NewGuid();
        var id = await CreateWorkoutAsync("Legs", Exercise(squat, 3, "10", 60m));

        var saved = await _coachApp.PutAsJsonAsync($"{Workouts}/{id}", new
        {
            Name = "Legs and push", Exercises = new[] { Exercise(press, 4, "8-12", 30m), Exercise(squat, 5, "5", 80m) },
        });

        saved.StatusCode.Should().Be(HttpStatusCode.OK, await saved.Content.ReadAsStringAsync());
        var workout = await OpenAsync(id);
        workout.GetProperty("name").GetString().Should().Be("Legs and push");
        workout.GetProperty("exercises").EnumerateArray()
            .Select(e => (e.GetProperty("exerciseId").GetGuid(), e.GetProperty("sets").GetInt32(), e.GetProperty("order").GetInt32()))
            .Should().Equal((press, 4, 1), (squat, 5, 2));
    }
}
