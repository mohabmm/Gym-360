using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Modules.Gyms.Domain.ValueObjects;
using GymApp.Modules.Gyms.Infrastructure.Data;
using GymApp.Modules.Identity.Application.Abstractions;
using GymApp.Modules.Identity.Application.Contracts;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.Repositories;
using GymApp.Modules.Identity.Domain.ValueObjects;
using GymApp.Tests.Integration.Abstractions;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.Identity;

/// <summary>
/// A coach the gym removed (POST /gyms/{gymId}/trainers/{trainerId}/reject) can no longer sign
/// in or refresh their token. Before, removal changed only the gym's data and sign-in went on
/// issuing tokens for that gym. A coach with no gym yet and a coach of another gym sign in as
/// before.
/// </summary>
public sealed class RemovedCoachSignInIntegrationTests : BaseIntegrationTest
{
    private const string Password = "StrongP@ss123!";
    private const string RemovedCode = "User.RemovedFromGym.Forbidden";

    public RemovedCoachSignInIntegrationTests(IntegrationTestWebAppFactory factory)
        : base(factory) { }

    private async Task<Guid> SeedGymAsync()
    {
        var gymsDb = Scope.ServiceProvider.GetRequiredService<GymsDbContext>();
        var gym = Gym.Create(
            Guid.NewGuid(),
            new GymDetails
            {
                Name = $"Removed Coach Gym {Guid.NewGuid():N}",
                Description = null,
                Address = new Address("Street", "Cairo", "Cairo", "Egypt", "11111"),
                ContactInfo = new ContactInfo("gym@test.com", "+201234567890"),
                GymCode = GymCode.Generate()
            });
        gym.Approve();
        gymsDb.Gyms.Add(gym);
        await gymsDb.SaveChangesAsync();
        return gym.Id;
    }

    /// <summary>A coach account, linked to <paramref name="gymId"/> when given.</summary>
    private async Task<(Guid Id, string Email)> CreateCoachAsync(Guid? gymId)
    {
        var email = $"coach-{Guid.NewGuid():N}@test.local";
        var user = User.Create(new NewUserDetails
        {
            Email = Email.Create(email).Value,
            PhoneNumber = PhoneNumber.Create($"+2010{Random.Shared.Next(10000000, 99999999)}").Value,
            PasswordHash = GetService<IPasswordHasher>().Hash(Password),
            FirstName = "Karim",
            LastName = "Coach",
            Gender = Gender.Male,
        }, UserRole.Trainer);
        user.Activate();
        if (gymId is { } gym)
            user.LinkToGym(new() { GymId = gym, Role = UserRole.Trainer }).IsSuccess.Should().BeTrue();

        await GetService<IUserRepository>().AddAsync(user);
        await GetService<IIdentityUnitOfWork>().SaveChangesAsync();
        return (user.Id, email);
    }

    private Task<HttpResponseMessage> LoginAsync(string email) =>
        HttpClient.PostAsJsonAsync("api/v1/identity/login", new { Email = email, Password });

    private Task<HttpResponseMessage> RefreshAsync(string refreshToken) =>
        HttpClient.PostAsJsonAsync("api/v1/identity/refresh-token", new { token = refreshToken });

    private Task<HttpResponseMessage> RejectAsync(Guid gymId, Guid coachId) =>
        CreateGymOwnerClient(gymId: gymId).PostAsync($"api/v1/gyms/{gymId}/trainers/{coachId}/reject", new { });

    private Task RemoveFromGymAsync(Guid gymId, Guid coachId) => RejectAsync(gymId, coachId).ShouldBeAsync(HttpStatusCode.OK);

    private static async Task<JsonElement> DataOf(HttpResponseMessage response)
    {
        response.StatusCode.Should().Be(HttpStatusCode.OK, await response.Content.ReadAsStringAsync());
        return (await response.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("data");
    }

    private static async Task AssertRemovedAsync(HttpResponseMessage response)
    {
        response.StatusCode.Should().Be(HttpStatusCode.Forbidden, await response.Content.ReadAsStringAsync());
        var error = (await response.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("errors")[0];
        error.GetProperty("code").GetString().Should().Be(RemovedCode);
    }

    [Fact]
    public async Task Removed_coach_can_neither_sign_in_nor_refresh()
    {
        var gymId = await SeedGymAsync();
        var coach = await CreateCoachAsync(gymId);

        var before = await DataOf(await LoginAsync(coach.Email));
        before.GetProperty("user").GetProperty("gymId").GetGuid().Should().Be(gymId);
        var refreshToken = before.GetProperty("refreshToken").GetString()!;

        await RemoveFromGymAsync(gymId, coach.Id);

        await AssertRemovedAsync(await LoginAsync(coach.Email));
        await AssertRemovedAsync(await RefreshAsync(refreshToken));
    }

    [Fact]
    public async Task Coach_of_the_gym_signs_in_and_refreshes_while_not_removed()
    {
        var gymId = await SeedGymAsync();
        var coach = await CreateCoachAsync(gymId);

        var login = await DataOf(await LoginAsync(coach.Email));
        var refreshed = await DataOf(await RefreshAsync(login.GetProperty("refreshToken").GetString()!));

        refreshed.GetProperty("user").GetProperty("gymId").GetGuid().Should().Be(gymId);
    }

    [Fact]
    public async Task Coach_with_no_gym_yet_signs_in_as_before()
    {
        var coach = await CreateCoachAsync(gymId: null);

        var login = await DataOf(await LoginAsync(coach.Email));

        login.GetProperty("user").GetProperty("role").GetString().Should().Be("trainer");
        login.GetProperty("user").GetProperty("gymId").ValueKind.Should().Be(JsonValueKind.Null);
    }

    [Fact]
    public async Task Removing_a_coach_from_one_gym_does_not_touch_a_coach_of_another_gym()
    {
        var gymA = await SeedGymAsync();
        var gymB = await SeedGymAsync();
        var removed = await CreateCoachAsync(gymA);
        var other = await CreateCoachAsync(gymB);

        await RemoveFromGymAsync(gymA, removed.Id);
        // Rejected at a gym they do not work at: that gym does not know them, and nothing changes for them.
        await RejectAsync(gymA, other.Id).ShouldBeAsync(HttpStatusCode.NotFound);

        await AssertRemovedAsync(await LoginAsync(removed.Email));
        var login = await DataOf(await LoginAsync(other.Email));
        login.GetProperty("user").GetProperty("gymId").GetGuid().Should().Be(gymB);
    }
}
