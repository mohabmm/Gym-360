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
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.Identity;

/// <summary>
/// A member the gym removed (DELETE /gyms/{gymId}/members/{memberId}) can no longer sign in or
/// refresh their token. Before, removal only took them off the gym's roster: their account kept
/// the active membership, so sign-in went on issuing tokens for that gym. Adding the member back
/// lets them in again. (The desk check-in rule is covered by RecordCheckInCommandHandlerTests.)
/// </summary>
public sealed class RemovedMemberSignInIntegrationTests : BaseIntegrationTest
{
    private const string Password = "StrongP@ss123!";
    private const string MemberNumber = "0001";

    public RemovedMemberSignInIntegrationTests(IntegrationTestWebAppFactory factory)
        : base(factory) { }

    private GymsDbContext GymsDb => Scope.ServiceProvider.GetRequiredService<GymsDbContext>();

    /// <summary>A member account with an active membership at a new gym, on its roster with a member number.</summary>
    private async Task<(Guid GymId, Guid MemberId, string Email)> SeedGymWithMemberAsync()
    {
        var email = $"member-{Guid.NewGuid():N}@test.local";
        var user = User.Create(new NewUserDetails
        {
            Email = Email.Create(email).Value,
            PhoneNumber = PhoneNumber.Create($"+2010{Random.Shared.Next(10000000, 99999999)}").Value,
            PasswordHash = GetService<IPasswordHasher>().Hash(Password),
            FirstName = "Mona",
            LastName = "Member",
            Gender = Gender.Female,
        }, UserRole.Trainee);
        user.Activate();

        var gym = Gym.Create(
            Guid.NewGuid(),
            new GymDetails
            {
                Name = $"Removed Member Gym {Guid.NewGuid():N}",
                Description = null,
                Address = new Address("Street", "Cairo", "Cairo", "Egypt", "11111"),
                ContactInfo = new ContactInfo("gym@test.com", "+201234567890"),
                GymCode = GymCode.Generate()
            });
        gym.Approve();
        var gymId = gym.Id;
        gym.AddMember(new MemberId(user.Id)).IsSuccess.Should().BeTrue();
        GymsDb.Gyms.Add(gym);
        GymsDb.GymMembers.Add(GymMember.Create(gymId, user.Id, MemberNumber, section: null));
        await GymsDb.SaveChangesAsync();

        user.LinkToGym(gymId, UserRole.Trainee, section: null, memberNumber: MemberNumber).IsSuccess.Should().BeTrue();
        await GetService<IUserRepository>().AddAsync(user);
        await GetService<IIdentityUnitOfWork>().SaveChangesAsync();
        return (gymId, user.Id, email);
    }

    private Task<HttpResponseMessage> LoginAsync(string email) =>
        HttpClient.PostAsJsonAsync("api/v1/identity/login", new { Email = email, Password });

    private Task<HttpResponseMessage> RefreshAsync(string refreshToken) =>
        HttpClient.PostAsJsonAsync("api/v1/identity/refresh-token", new { token = refreshToken });

    private async Task RemoveFromGymAsync(Guid gymId, Guid memberId)
    {
        var response = await CreateGymOwnerClient(gymId: gymId)
            .DeleteAsync($"api/v1/gyms/{gymId}/members/{memberId}");
        response.StatusCode.Should().Be(HttpStatusCode.NoContent, await response.Content.ReadAsStringAsync());
    }

    private async Task AddBackToRosterAsync(Guid gymId, Guid memberId)
    {
        // The removal went through the API in its own scope; drop this scope's stale copy of
        // the gym (it still lists the member) so the roster is read as it is stored now.
        GymsDb.ChangeTracker.Clear();
        var gym = await GymsDb.Gyms.FirstAsync(g => g.Id == gymId);
        gym.AddMember(new MemberId(memberId)).IsSuccess.Should().BeTrue();
        await GymsDb.SaveChangesAsync();
    }

    private static async Task AssertRemovedAsync(HttpResponseMessage response)
    {
        response.StatusCode.Should().Be(HttpStatusCode.Forbidden, await response.Content.ReadAsStringAsync());
        var error = (await response.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("errors")[0];
        error.GetProperty("code").GetString().Should().Be("User.RemovedFromGym.Forbidden");
    }

    private static async Task<string> RefreshTokenOf(HttpResponseMessage login)
    {
        login.StatusCode.Should().Be(HttpStatusCode.OK, await login.Content.ReadAsStringAsync());
        return (await login.Content.ReadFromJsonAsync<JsonElement>())
            .GetProperty("data").GetProperty("refreshToken").GetString()!;
    }

    [Fact]
    public async Task Removed_member_can_neither_sign_in_nor_refresh()
    {
        var (gymId, memberId, email) = await SeedGymWithMemberAsync();
        var refreshToken = await RefreshTokenOf(await LoginAsync(email));

        await RemoveFromGymAsync(gymId, memberId);

        await AssertRemovedAsync(await LoginAsync(email));
        await AssertRemovedAsync(await RefreshAsync(refreshToken));
    }

    [Fact]
    public async Task Member_added_back_signs_in_again()
    {
        var (gymId, memberId, email) = await SeedGymWithMemberAsync();
        await RemoveFromGymAsync(gymId, memberId);
        await AssertRemovedAsync(await LoginAsync(email));

        await AddBackToRosterAsync(gymId, memberId);

        (await LoginAsync(email)).StatusCode.Should().Be(HttpStatusCode.OK);
    }

    [Fact]
    public async Task Member_still_on_the_roster_signs_in_and_refreshes()
    {
        var (_, _, email) = await SeedGymWithMemberAsync();

        var refreshed = await RefreshAsync(await RefreshTokenOf(await LoginAsync(email)));

        refreshed.StatusCode.Should().Be(HttpStatusCode.OK, await refreshed.Content.ReadAsStringAsync());
    }
}
