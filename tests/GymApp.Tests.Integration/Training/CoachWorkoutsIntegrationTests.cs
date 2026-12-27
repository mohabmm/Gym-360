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
    private const string Assignments = "api/v1/training/workout-assignments";

    private readonly Guid _gym = Guid.NewGuid();
    private readonly Guid _coach = Guid.NewGuid();
    private readonly Guid _squat = Guid.NewGuid();
    private readonly HttpClient _coachApp;
    private readonly HttpClient _otherCoach;

    public CoachWorkoutsIntegrationTests(IntegrationTestWebAppFactory factory)
        : base(factory)
    {
        _coachApp = InGym(CreateTrainerClient(_coach, _gym));
        _otherCoach = InGym(CreateTrainerClient(gymId: _gym));
    }

    private HttpClient InGym(HttpClient client)
    {
        client.DefaultRequestHeaders.Add("X-Gym-Id", _gym.ToString());
        return client;
    }

    private static object Exercise(Guid id, int sets, string reps, decimal? weight = null) =>
        new { ExerciseId = id, Sets = sets, Reps = reps, Weight = weight, RestSeconds = 60, Notes = "Slow" };

    private async Task<Guid> MakeWorkoutAsync(string name, params object[] exercises) =>
        (await _coachApp.CreateAsync(Workouts, new
        {
            GymId = _gym, Name = name, NameAr = "يوم الرجل", Exercises = exercises, EstimatedDuration = 45, IsTemplate = false,
        })).GetGuid();

    private static List<(Guid, int, string?)> Rows(JsonElement workout) =>
        workout.GetProperty("exercises").EnumerateArray()
            .Select(e => (e.GetProperty("exerciseId").GetGuid(), e.GetProperty("sets").GetInt32(), e.GetProperty("reps").GetString()))
            .ToList();

    [Fact]
    public async Task A_coach_changes_the_exercises_of_a_workout_and_finds_the_new_ones_in_order()
    {
        var press = Guid.NewGuid();
        var id = await MakeWorkoutAsync("Legs", Exercise(_squat, 3, "10", 60m));

        await _coachApp.PutAsJsonAsync($"{Workouts}/{id}", new
        {
            Name = "Legs and push", Exercises = new[] { Exercise(press, 4, "8-12", 30m), Exercise(_squat, 5, "5", 82.5m) },
        }).DataAsync();

        var workout = await _coachApp.ReadAsync($"{Workouts}/{id}");
        workout.GetProperty("name").GetString().Should().Be("Legs and push");
        workout.GetProperty("nameAr").GetString().Should().Be("يوم الرجل", "what was not sent stays");
        Rows(workout).Should().Equal((press, 4, "8-12"), (_squat, 5, "5"));
        workout.GetProperty("exercises")[1].GetProperty("weight").GetDecimal().Should().Be(82.5m);
    }

    [Fact]
    public async Task Another_coach_cannot_change_the_workout_and_does_not_get_it_in_their_list()
    {
        var id = await MakeWorkoutAsync("Legs", Exercise(_squat, 3, "10"));

        var refused = await _otherCoach.PutAsJsonAsync($"{Workouts}/{id}", new { Name = "Mine now" });

        refused.StatusCode.Should().Be(HttpStatusCode.Forbidden);
        (await _coachApp.ReadAsync(Workouts)).Column<string>("name").Should().Equal("Legs");
        (await _otherCoach.ReadAsync(Workouts)).GetArrayLength().Should().Be(0);
    }

    [Fact]
    public async Task A_workout_kept_as_a_template_is_a_copy_the_whole_gym_can_use()
    {
        var id = await MakeWorkoutAsync("Legs", Exercise(_squat, 3, "10", 60m));
        await _coachApp.PostAsync($"{Workouts}/{id}/save-template", null).DataAsync();
        await _coachApp.PutAsJsonAsync($"{Workouts}/{id}", new { Name = "Changed later" }).DataAsync();

        var templates = await _otherCoach.ReadAsync("api/v1/training/templates");

        templates.Column<string>("name").Should().Equal("Legs");
        Rows(await _otherCoach.ReadAsync($"{Workouts}/{templates[0].GetProperty("id").GetGuid()}")).Should().Equal((_squat, 3, "10"));
        (await CreateTrainerClient(gymId: Guid.NewGuid()).ReadAsync("api/v1/training/templates")).GetArrayLength().Should().Be(0);
    }

    private Task<HttpResponseMessage> GiveAsync(HttpClient coach, Guid member, Guid workout) =>
        coach.PostAsJsonAsync("api/v1/training/assignments/workout", new
        {
            ClientId = member, GymId = _gym, WorkoutId = workout, StartDate = DateTime.UtcNow.Date.AddDays(1), Notes = "Twice a week",
        });

    [Fact]
    public async Task A_member_gets_the_workout_and_is_told_about_it()
    {
        var member = Guid.NewGuid();
        await CoachClientSeed.AssignPackageAsync(Scope.ServiceProvider, new(_gym, _coach, member));
        var id = await MakeWorkoutAsync("Legs", Exercise(_squat, 3, "10"));

        await GiveAsync(_coachApp, member, id).DataAsync();

        var memberApp = InGym(CreateTraineeClient(member, _gym));
        (await memberApp.ReadAsync(Assignments)).Column<Guid>("workoutId").Should().Equal(id);
        (await _coachApp.ReadAsync($"{Assignments}?clientId={member}")).Column<string>("notes").Should().Equal("Twice a week");
        (await _otherCoach.ReadAsync($"{Assignments}?clientId={member}")).GetArrayLength().Should().Be(0);
        (await FirstNoticeAsync(memberApp)).Should().Contain("يوم الرجل");
    }

    // Written by the outbox job a moment later.
    private static async Task<string?> FirstNoticeAsync(HttpClient member)
    {
        for (var attempt = 0; attempt < 60; attempt++)
        {
            var notices = (await member.ReadAsync("api/v1/communication/notifications?page=1&pageSize=5")).GetProperty("items");
            if (notices.GetArrayLength() > 0)
                return notices[0].GetProperty("body").GetString();
            await Task.Delay(500);
        }

        return null;
    }

    [Fact]
    public async Task A_coach_gives_workouts_to_their_own_clients_only()
    {
        var member = Guid.NewGuid();
        var id = await MakeWorkoutAsync("Legs", Exercise(_squat, 3, "10"));

        (await GiveAsync(_coachApp, member, id)).StatusCode.Should().Be(HttpStatusCode.Forbidden);

        (await InGym(CreateTraineeClient(member, _gym)).ReadAsync(Assignments)).GetArrayLength().Should().Be(0);
    }

    [Fact]
    public async Task A_program_keeps_its_weeks_and_days()
    {
        var workout = await MakeWorkoutAsync("Legs", Exercise(_squat, 3, "10"));
        object Week(int number, string day) => new { WeekNumber = number, Theme = $"Week {number}", DayWorkouts = new[] { new { DayOfWeek = day, WorkoutId = workout } } };

        var id = (await _coachApp.CreateAsync("api/v1/training/programs", new
        {
            GymId = _gym, Name = "First month", DurationWeeks = 4, Weeks = new[] { Week(2, "Monday"), Week(1, "Saturday") }, IsTemplate = false,
        })).GetGuid();

        var weeks = (await _coachApp.ReadAsync($"api/v1/training/programs/{id}")).GetProperty("weeks");
        weeks.Column<int>("weekNumber").Should().Equal(1, 2);
        weeks[0].GetProperty("dayWorkouts").Column<string>("dayOfWeek").Should().Equal("Saturday");
        weeks[0].GetProperty("dayWorkouts").Column<Guid>("workoutId").Should().Equal(workout);
        (await _coachApp.ReadAsync($"api/v1/training/programs?trainerId={_coach}&gymId={_gym}")).Column<int>("weekCount").Should().Equal(2);
    }

    private Task<JsonElement> AddExerciseAsync(string name) => _coachApp.CreateAsync("api/v1/training/exercises", new
    {
        Name = name, NameAr = "دفع الزلاجة", MuscleGroups = new[] { "Legs" }, Equipment = "Other", Category = "Strength",
        Scope = "GymSpecific", GymId = _gym, CreatedBy = Guid.NewGuid(),
    });

    [Fact]
    public async Task A_gyms_own_exercise_is_found_in_that_gym_only()
    {
        await AddExerciseAsync("Sled push");

        var own = await _otherCoach.ReadAsync("api/v1/training/exercises/custom");
        own.Column<string>("name").Should().Equal("Sled push");
        own.Column<Guid>("createdBy").Should().Equal(new[] { _coach }, "the signed-in coach made it, whoever the request names");
        (await SearchAsync("الزلاجة", _gym)).Should().Equal("Sled push");
        (await SearchAsync("الزلاجة", Guid.NewGuid())).Should().BeEmpty();
    }

    private async Task<List<string>> SearchAsync(string words, Guid gym) =>
        (await _coachApp.ReadAsync($"api/v1/training/exercises?gymId={gym}&search={Uri.EscapeDataString(words)}&page=1&pageSize=10"))
            .GetProperty("items").Column<string>("name");

    [Theory]
    [InlineData("api/v1/training/workouts")]
    [InlineData("api/v1/training/programs")]
    [InlineData("api/v1/training/exercises")]
    [InlineData("api/v1/training/assignments/workout")]
    [InlineData("api/v1/training/workout-logs")]
    public async Task A_member_makes_and_gives_nothing(string url) =>
        (await InGym(CreateTraineeClient(gymId: _gym)).PostAsJsonAsync(url, new { })).StatusCode.Should().Be(HttpStatusCode.Forbidden);
}
