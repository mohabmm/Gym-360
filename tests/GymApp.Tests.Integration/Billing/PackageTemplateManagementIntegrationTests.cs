using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Tests.Integration.Abstractions;
using GymApp.Tests.Integration.Pt;

namespace GymApp.Tests.Integration.Billing;

/// <summary>
/// The gym's PT packages (sessions + price) are what members see on the trial-complete screen,
/// so only that gym's staff (owner, manager or front desk) may create, edit, hide or show them.
/// </summary>
public sealed class PackageTemplateManagementIntegrationTests : BaseIntegrationTest
{
    private const string TemplatesUrl = "api/v1/billing/package-templates";

    private readonly Guid _traineeId = Guid.NewGuid();

    public PackageTemplateManagementIntegrationTests(IntegrationTestWebAppFactory factory)
        : base(factory) { }

    [Fact]
    public async Task Owner_creates_edits_hides_and_shows_a_package()
    {
        var gymId = await PtTestGym.RegisterAsync(Factory.Services, _traineeId);
        var owner = Scoped(CreateGymOwnerClient(gymId: gymId), gymId);

        var id = await CreateAsync(owner, gymId, new Offer("8 sessions", 8, 200m));

        var edit = await owner.PutAsJsonAsync($"{TemplatesUrl}/{id}", new { name = "10 sessions", sessionCount = 10, pricePerSession = 180m });
        edit.StatusCode.Should().Be(HttpStatusCode.OK, await edit.Content.ReadAsStringAsync());
        var edited = await FindAsync(owner, gymId, id);
        edited.GetProperty("name").GetString().Should().Be("10 sessions");
        edited.GetProperty("sessionCount").GetInt32().Should().Be(10);
        edited.GetProperty("totalPrice").GetDecimal().Should().Be(1800m);

        (await owner.PutAsJsonAsync($"{TemplatesUrl}/{id}", new { isActive = false })).StatusCode.Should().Be(HttpStatusCode.OK);
        (await FindAsync(owner, gymId, id)).GetProperty("isActive").GetBoolean().Should().BeFalse();

        (await owner.PutAsJsonAsync($"{TemplatesUrl}/{id}", new { isActive = true })).StatusCode.Should().Be(HttpStatusCode.OK);
        (await FindAsync(owner, gymId, id)).GetProperty("isActive").GetBoolean().Should().BeTrue();
    }

    [Fact]
    public async Task Members_never_see_hidden_packages()
    {
        var gymId = await PtTestGym.RegisterAsync(Factory.Services, _traineeId);
        var owner = Scoped(CreateGymOwnerClient(gymId: gymId), gymId);
        var shown = await CreateAsync(owner, gymId, new Offer("8 sessions", 8, 200m));
        var hidden = await CreateAsync(owner, gymId, new Offer("4 sessions", 4, 250m));
        (await owner.PutAsJsonAsync($"{TemplatesUrl}/{hidden}", new { isActive = false })).StatusCode.Should().Be(HttpStatusCode.OK);

        var trainee = Scoped(CreateTraineeClient(_traineeId, gymId), gymId);
        var data = await PtTestGym.DataAsync(trainee, $"{TemplatesUrl}?gymId={gymId}&includeInactive=true");
        var ids = (data.ValueKind == JsonValueKind.Array ? data : data.GetProperty("items"))
            .EnumerateArray().Select(t => t.GetProperty("id").GetGuid()).ToList();

        ids.Should().Contain(shown).And.NotContain(hidden);
    }

    // The answer to the first "add" was lost and the desk pressed again: two of the same in the list.
    [Fact]
    public async Task The_same_package_added_again_is_the_one_already_there()
    {
        var gymId = await PtTestGym.RegisterAsync(Factory.Services, _traineeId);
        var owner = Scoped(CreateGymOwnerClient(gymId: gymId), gymId);

        Task<JsonElement> AddAsync(decimal total) =>
            owner.CreateAsync(TemplatesUrl, new { gymId, name = "7 حصص", sessionCount = 7, pricePerSession = total / 7, totalPrice = total });

        var first = (await AddAsync(3000m)).GetGuid();
        var again = (await AddAsync(3000m)).GetGuid();
        var dearer = (await AddAsync(3500m)).GetGuid();

        again.Should().Be(first);
        dearer.Should().NotBe(first);
    }

    [Fact]
    public async Task A_package_added_by_mistake_is_deleted_and_one_that_was_sold_stays()
    {
        var gymId = await PtTestGym.RegisterAsync(Factory.Services, _traineeId);
        var owner = Scoped(CreateGymOwnerClient(gymId: gymId), gymId);
        var mistake = await CreateAsync(owner, gymId, new Offer("40 sessions", 40, 200m));
        var sold = await CreateAsync(owner, gymId, new Offer("4 sessions", 4, 200m));
        await owner.CreateAsync("api/v1/billing/packages/assign", new { gymId, trainerId = Guid.NewGuid(), memberId = _traineeId, templateId = sold });

        (await owner.DeleteAsync($"{TemplatesUrl}/{mistake}")).StatusCode.Should().Be(HttpStatusCode.NoContent);
        (await owner.DeleteAsync($"{TemplatesUrl}/{sold}")).StatusCode.Should().Be(HttpStatusCode.Conflict);

        var left = await PtTestGym.DataAsync(owner, $"{TemplatesUrl}?includeInactive=true");
        left.Column<Guid>("id").Should().Equal(sold);
    }

    // Packages in this gym never end by date, and the member read "valid for 60 days".
    [Fact]
    public async Task Days_that_are_not_applied_are_not_promised_to_who_buys()
    {
        var gymId = await PtTestGym.RegisterAsync(Factory.Services, _traineeId);
        var owner = Scoped(CreateGymOwnerClient(gymId: gymId), gymId);
        await owner.CreateAsync(TemplatesUrl, new { gymId, name = "8 حصص", sessionCount = 8, pricePerSession = 325m, totalPrice = 2600m, validityDays = 60 });

        var forSale = await PtTestGym.DataAsync(Scoped(CreateTraineeClient(_traineeId, gymId), gymId), TemplatesUrl);
        var managed = await PtTestGym.DataAsync(owner, $"{TemplatesUrl}?includeInactive=true");

        forSale[0].GetProperty("validityDays").ValueKind.Should().Be(JsonValueKind.Null);
        managed[0].GetProperty("validityDays").GetInt32().Should().Be(60);
    }

    [Theory]
    [InlineData("Manager")]
    [InlineData("Receptionist")]
    public async Task Gym_staff_can_create_and_edit_a_package(string subRole)
    {
        var gymId = await PtTestGym.RegisterAsync(Factory.Services, _traineeId);
        var staff = Scoped(CreateAuthenticatedClient(
            new TestPrincipal("gym_staff") { GymId = gymId, StaffRole = "staff", StaffSubRole = subRole }), gymId);

        var id = await CreateAsync(staff, gymId, new Offer("12 sessions", 12, 150m));

        (await staff.PutAsJsonAsync($"{TemplatesUrl}/{id}", new { pricePerSession = 140m })).StatusCode.Should().Be(HttpStatusCode.OK);
        (await FindAsync(staff, gymId, id)).GetProperty("pricePerSession").GetDecimal().Should().Be(140m);
    }

    [Theory]
    [InlineData("trainee")]
    [InlineData("trainer")]
    public async Task Members_and_coaches_cannot_create_or_edit_packages(string who)
    {
        var gymId = await PtTestGym.RegisterAsync(Factory.Services, _traineeId);
        var owner = Scoped(CreateGymOwnerClient(gymId: gymId), gymId);
        var id = await CreateAsync(owner, gymId, new Offer("8 sessions", 8, 200m));

        var caller = Scoped(who == "trainee" ? CreateTraineeClient(gymId: gymId) : CreateTrainerClient(gymId: gymId), gymId);

        (await caller.PostAsJsonAsync(TemplatesUrl, new { gymId, name = "Free", sessionCount = 50, pricePerSession = 1m }))
            .StatusCode.Should().Be(HttpStatusCode.Forbidden);
        (await caller.PutAsJsonAsync($"{TemplatesUrl}/{id}", new { pricePerSession = 1m }))
            .StatusCode.Should().Be(HttpStatusCode.Forbidden);
        (await FindAsync(owner, gymId, id)).GetProperty("pricePerSession").GetDecimal().Should().Be(200m);
    }

    [Fact]
    public async Task Owner_cannot_create_a_package_for_another_gym()
    {
        var gymId = await PtTestGym.RegisterAsync(Factory.Services, _traineeId);
        var owner = Scoped(CreateGymOwnerClient(gymId: gymId), gymId);

        var response = await owner.PostAsJsonAsync(TemplatesUrl, new { gymId = Guid.NewGuid(), name = "X", sessionCount = 5, pricePerSession = 100m });

        response.StatusCode.Should().Be(HttpStatusCode.Forbidden);
    }

    [Fact]
    public async Task A_package_keeps_how_many_days_it_stays_valid()
    {
        var gymId = await PtTestGym.RegisterAsync(Factory.Services, _traineeId);
        var owner = Scoped(CreateGymOwnerClient(gymId: gymId), gymId);

        var created = await owner.PostAsJsonAsync(TemplatesUrl,
            new { gymId, name = "10 Sessions", sessionCount = 10, pricePerSession = 180m, validityDays = 20 });
        created.StatusCode.Should().Be(HttpStatusCode.Created, await created.Content.ReadAsStringAsync());
        var id = JsonDocument.Parse(await created.Content.ReadAsStringAsync()).RootElement.GetProperty("data").GetGuid();
        (await FindAsync(owner, gymId, id)).GetProperty("validityDays").GetInt32().Should().Be(20);

        (await owner.PutAsJsonAsync($"{TemplatesUrl}/{id}", new { validityDays = 40 })).StatusCode.Should().Be(HttpStatusCode.OK);
        (await FindAsync(owner, gymId, id)).GetProperty("validityDays").GetInt32().Should().Be(40);

        // An edit that leaves it out keeps it.
        (await owner.PutAsJsonAsync($"{TemplatesUrl}/{id}", new { pricePerSession = 170m })).StatusCode.Should().Be(HttpStatusCode.OK);
        (await FindAsync(owner, gymId, id)).GetProperty("validityDays").GetInt32().Should().Be(40);

        (await owner.PostAsJsonAsync(TemplatesUrl, new { gymId, name = "Bad", sessionCount = 5, pricePerSession = 100m, validityDays = 0 }))
            .StatusCode.Should().Be(HttpStatusCode.BadRequest);
        (await owner.PutAsJsonAsync($"{TemplatesUrl}/{id}", new { validityDays = 731 }))
            .StatusCode.Should().Be(HttpStatusCode.BadRequest);

        // Emptying the field in the app sends clearValidity: the limit is removed.
        (await owner.PutAsJsonAsync($"{TemplatesUrl}/{id}", new { clearValidity = true })).StatusCode.Should().Be(HttpStatusCode.OK);
        (await FindAsync(owner, gymId, id)).GetProperty("validityDays").ValueKind.Should().Be(JsonValueKind.Null);
    }

    [Fact]
    public async Task A_package_without_a_validity_reads_back_empty()
    {
        var gymId = await PtTestGym.RegisterAsync(Factory.Services, _traineeId);
        var owner = Scoped(CreateGymOwnerClient(gymId: gymId), gymId);

        var id = await CreateAsync(owner, gymId, new Offer("8 sessions", 8, 200m));

        (await FindAsync(owner, gymId, id)).GetProperty("validityDays").ValueKind.Should().Be(JsonValueKind.Null);
    }

    [Fact]
    public async Task Editing_a_package_that_does_not_exist_is_not_found()
    {
        var gymId = await PtTestGym.RegisterAsync(Factory.Services, _traineeId);
        var owner = Scoped(CreateGymOwnerClient(gymId: gymId), gymId);

        var response = await owner.PutAsJsonAsync($"{TemplatesUrl}/{Guid.NewGuid()}", new { pricePerSession = 99m });

        response.StatusCode.Should().Be(HttpStatusCode.NotFound);
    }

    private static HttpClient Scoped(HttpClient client, Guid gymId)
    {
        client.DefaultRequestHeaders.Add("X-Gym-Id", gymId.ToString());
        return client;
    }

    private sealed record Offer(string Name, int Sessions, decimal Price);

    private static async Task<Guid> CreateAsync(HttpClient client, Guid gymId, Offer offer)
    {
        var created = await client.PostAsJsonAsync(TemplatesUrl,
            new { gymId, name = offer.Name, sessionCount = offer.Sessions, pricePerSession = offer.Price });
        var body = await created.Content.ReadAsStringAsync();
        created.StatusCode.Should().Be(HttpStatusCode.Created, body);
        return JsonDocument.Parse(body).RootElement.GetProperty("data").GetGuid();
    }

    private static async Task<JsonElement> FindAsync(HttpClient client, Guid gymId, Guid id)
    {
        var data = await PtTestGym.DataAsync(client, $"{TemplatesUrl}?gymId={gymId}&includeInactive=true");
        var items = data.ValueKind == JsonValueKind.Array ? data : data.GetProperty("items");
        return items.EnumerateArray().Single(t => t.GetProperty("id").GetGuid() == id);
    }
}
