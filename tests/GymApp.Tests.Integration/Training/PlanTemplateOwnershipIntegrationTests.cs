using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Tests.Integration.Abstractions;
using GymApp.Tests.Integration.Pt;

namespace GymApp.Tests.Integration.Training;

/// <summary>Who may copy and remove a plan template: a coach their own, the owner or manager the gym's.</summary>
public sealed class PlanTemplateOwnershipIntegrationTests : BaseIntegrationTest
{
    private const string Templates = "api/v1/training/plan-templates";

    private HttpClient _owner = null!;
    private HttpClient _coach = null!;
    private HttpClient _otherCoach = null!;

    public PlanTemplateOwnershipIntegrationTests(IntegrationTestWebAppFactory factory) : base(factory) { }

    public override async Task InitializeAsync()
    {
        var gym = await PtTestGym.RegisterAsync(Factory.Services, Guid.NewGuid());
        HttpClient InGym(HttpClient client)
        {
            client.DefaultRequestHeaders.Add("X-Gym-Id", gym.ToString());
            return client;
        }

        _owner = InGym(CreateGymOwnerClient(gymId: gym));
        _coach = InGym(CreateTrainerClient(gymId: gym));
        _otherCoach = InGym(CreateTrainerClient(gymId: gym));
    }

    private static async Task<Guid> MakeAsync(HttpClient author, string name, bool forTheGym)
    {
        var exercises = new[] { new { key = "", name = "Goblet Squat", sets = 3, reps = "12", restSeconds = 60 } };
        var weeks = new[] { new { week = 1, days = new[] { new { key = "", title = "Day A", titleAr = "اليوم أ", exercises } } } };
        var made = await author.CreateAsync(Templates, new
        {
            asGymTemplate = forTheGym, content = new { name, goal = "FatLoss", document = new { schemaVersion = 1, weeks } },
        });
        return made.GetProperty("summary").GetProperty("id").GetGuid();
    }

    private static async Task<List<string>> NamesAsync(HttpClient reader) =>
        (await reader.ReadAsync(Templates)).EnumerateArray()
            .Where(t => !t.GetProperty("isSample").GetBoolean()).Select(t => t.GetProperty("name").GetString()!).ToList();

    [Fact]
    public async Task A_coach_removes_their_own_template_and_nobody_elses()
    {
        var gyms = await MakeAsync(_owner, "House plan", forTheGym: true);
        var own = await MakeAsync(_coach, "My own", forTheGym: false);

        (await _coach.DeleteAsync($"{Templates}/{gyms}")).IsSuccessStatusCode.Should().BeFalse("the gym's template is not the coach's to remove");
        (await _otherCoach.DeleteAsync($"{Templates}/{own}")).IsSuccessStatusCode.Should().BeFalse();
        (await NamesAsync(_coach)).Should().BeEquivalentTo("House plan", "My own");

        await _coach.DeleteAsync($"{Templates}/{own}").DataAsync();
        await _owner.DeleteAsync($"{Templates}/{gyms}").DataAsync();
        (await NamesAsync(_coach)).Should().BeEmpty();
    }

    [Fact]
    public async Task A_coach_makes_the_gyms_template_their_own_but_not_their_own_the_gyms()
    {
        var gyms = await MakeAsync(_owner, "House plan", forTheGym: true);
        Task<HttpResponseMessage> CopyAsync(HttpClient by, string name, bool forTheGym) =>
            by.PostAsJsonAsync($"{Templates}/{gyms}/duplicate", new { asGymTemplate = forTheGym, name });

        (await CopyAsync(_coach, "For everyone", forTheGym: true)).StatusCode.Should().Be(HttpStatusCode.Forbidden);
        await CopyAsync(_coach, "Mine", forTheGym: false).DataAsync();
        await CopyAsync(_owner, "House plan 2", forTheGym: true).DataAsync();

        (await NamesAsync(_coach)).Should().BeEquivalentTo("House plan", "House plan 2", "Mine");
        (await NamesAsync(_otherCoach)).Should().BeEquivalentTo("House plan", "House plan 2");
    }
}
