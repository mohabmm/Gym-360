using System.Net;
using System.Text.Json;
using GymApp.Common.Infrastructure.Outbox;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.ValueObjects;
using GymApp.Modules.Identity.Infrastructure.Persistence;
using GymApp.Tests.Integration.Abstractions;
using Microsoft.EntityFrameworkCore;

namespace GymApp.Tests.Integration.Identity;

/// <summary>
/// A member or a coach whose first password was lost, or who came from the gym's old list: the desk
/// gives them a new one from their page.
/// </summary>
public sealed class FirstPasswordIntegrationTests : BaseIntegrationTest
{
    private readonly Guid _gymId = Guid.NewGuid();

    public FirstPasswordIntegrationTests(IntegrationTestWebAppFactory factory)
        : base(factory) { }

    private Task<User> MemberAsync(Guid? gym = null, UserRole role = UserRole.Trainee) =>
        AccountSeed.CreateAsync(Factory.Services, role, u => u.LinkToGym(new() { GymId = gym ?? _gymId, Role = role, MemberNumber = "0007" }));

    private static string Url(User person) => $"api/v1/identity/users/{person.Id}/first-password";

    private Task<HttpResponseMessage> SignInAsync(string email, string password) =>
        HttpClient.PostAsync("api/v1/identity/login", new { email, password });

    [Theory]
    [InlineData(UserRole.Trainee)]
    [InlineData(UserRole.Trainer)]
    public async Task The_person_signs_in_with_the_new_one_and_the_old_one_and_old_phones_stop_working(UserRole role)
    {
        var person = await MemberAsync(role: role);
        var oldPhone = (await (await SignInAsync(person.Email.Value, AccountSeed.Password)).DataAsync()).GetProperty("refreshToken").GetString();

        var given = await (await CreateStaffClient(gymId: _gymId).PostAsync(Url(person), new { })).DataAsync();

        given.GetProperty("email").GetString().Should().Be(person.Email.Value);
        await SignInAsync(person.Email.Value, AccountSeed.Password).ShouldBeAsync(HttpStatusCode.Unauthorized);
        await HttpClient.PostAsync("api/v1/identity/refresh-token", new { refreshToken = oldPhone }).ShouldBeAsync(HttpStatusCode.Unauthorized);
        await SignInAsync(person.Email.Value, given.GetProperty("initialPassword").GetString()!).ShouldBeAsync(HttpStatusCode.OK);
    }

    [Fact]
    public async Task Who_gave_it_is_kept_and_the_password_is_kept_nowhere()
    {
        var (person, desk) = (await MemberAsync(), Guid.NewGuid());

        var given = await (await CreateStaffClient(desk, _gymId).PostAsync(Url(person), new { })).DataAsync();

        var password = given.GetProperty("initialPassword").GetString()!;
        var db = GetService<IdentityDbContext>();
        var kept = await db.Set<OutboxMessage>().AsNoTracking().Where(m => m.Content.Contains(person.Id.ToString())).ToListAsync();
        kept.Should().OnlyContain(m => !m.Content.Contains(password));
        var record = JsonDocument.Parse(kept.Single(m => m.Type == "FirstPasswordGivenDomainEvent").Content).RootElement;
        (record.GetProperty("GivenBy").GetGuid(), record.GetProperty("GymId").GetGuid()).Should().Be((desk, _gymId));
        (await AccountSeed.FindAsync(Factory.Services, person.Id))!.PasswordHash.Should().NotContain(password);
    }

    [Fact]
    public async Task A_member_from_an_old_list_with_no_email_gets_one_and_signs_in()
    {
        var person = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainee, u =>
        {
            u.LinkToGym(new() { GymId = _gymId, Role = UserRole.Trainee, MemberNumber = "0007" });
            u.SetSignInEmail(Email.Create($"imported-0007-{Guid.NewGuid():N}@gymapp.local").Value);
            u.UpdatePasswordHash(string.Empty);
        });
        var desk = CreateStaffClient(gymId: _gymId);
        var email = $"mona-{Guid.NewGuid():N}@test.com";

        (await desk.PostAsync(Url(person), new { }).ErrorCodeAsync()).Should().Be("User.SignInEmailMissing");
        var given = await (await desk.PostAsync(Url(person), new { email })).DataAsync();

        await SignInAsync(email, given.GetProperty("initialPassword").GetString()!).ShouldBeAsync(HttpStatusCode.OK);
    }

    [Fact]
    public async Task Only_the_desk_of_their_own_gym_can_give_one()
    {
        var person = await MemberAsync();

        await HttpClient.PostAsync(Url(person), new { }).ShouldBeAsync(HttpStatusCode.Unauthorized);
        await CreateTraineeClient(gymId: _gymId).PostAsync(Url(person), new { }).ShouldBeAsync(HttpStatusCode.Forbidden);
        await CreateTrainerClient(gymId: _gymId).PostAsync(Url(person), new { }).ShouldBeAsync(HttpStatusCode.Forbidden);
        await CreateStaffClient(gymId: Guid.NewGuid()).PostAsync(Url(person), new { }).ShouldBeAsync(HttpStatusCode.NotFound);
        await CreateGymOwnerClient(gymId: _gymId).PostAsync(Url(person), new { }).ShouldBeAsync(HttpStatusCode.OK);
    }
}
