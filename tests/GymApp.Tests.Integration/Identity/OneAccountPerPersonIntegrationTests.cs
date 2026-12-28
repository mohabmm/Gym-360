using System.Net;
using GymApp.Modules.Gyms.IntegrationEvents;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Infrastructure.Persistence;
using GymApp.Tests.Integration.Abstractions;
using MediatR;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.Identity;

/// <summary>A person keeps one account whatever they do next: change gyms, open a second one, or get locked out.</summary>
public sealed class OneAccountPerPersonIntegrationTests : BaseIntegrationTest
{
    private readonly Guid _oldGym = Guid.NewGuid();

    public OneAccountPerPersonIntegrationTests(IntegrationTestWebAppFactory factory) : base(factory) { }

    private Task<User> WorkedInTheOldGymAsync(UserRole role, bool hasLeft) => AccountSeed.CreateAsync(Factory.Services, role, person =>
    {
        person.LinkToGym(new() { GymId = _oldGym, Role = role, MemberNumber = "7" });
        if (hasLeft)
            person.LeaveGym(_oldGym, role);
    });

    private async Task<(Guid Gym, HttpResponseMessage Answer)> HireAsync(User person)
    {
        var gym = (await GymSeed.ActiveGymAsync(Factory.Services)).Id;
        var answer = await CreateGymOwnerClient(gymId: gym).PostAsync($"api/v1/gyms/{gym}/staff/create", new
        {
            email = person.Email.Value, password = "AnotherP@ss1", firstName = "Someone", lastName = "New", staffSubRole = "Receptionist",
        });
        return (gym, answer);
    }

    private async Task<List<(Guid Gym, bool IsActive)>> GymsOfAsync(User person) =>
        (await AccountSeed.FindAsync(Factory.Services, person.Id))!.GymMemberships.Select(m => (m.GymId, m.IsActive)).ToList();

    [Fact]
    public async Task A_receptionist_who_left_one_gym_is_hired_by_another_on_the_same_account()
    {
        var person = await WorkedInTheOldGymAsync(UserRole.GymStaff, hasLeft: true);

        var (gym, answer) = await HireAsync(person);

        (await answer.DataAsync(HttpStatusCode.Created)).GetProperty("userId").GetGuid().Should().Be(person.Id);
        (await GymsOfAsync(person)).Should().BeEquivalentTo([(_oldGym, false), (gym, true)]);
    }

    [Theory]
    [InlineData(UserRole.GymStaff, false, "User.AlreadyHasActiveMembership")] // still works for the other gym
    [InlineData(UserRole.Trainee, true, "User.EmailReservedForOtherRole")] // a member's own account never turns into a staff one
    [InlineData(UserRole.Trainer, true, "User.EmailReservedForOtherRole")]
    public async Task Someone_elses_account_is_not_taken_over_by_typing_its_email(UserRole role, bool hasLeft, string reason)
    {
        var person = await WorkedInTheOldGymAsync(role, hasLeft);

        var (_, answer) = await HireAsync(person);

        answer.IsSuccessStatusCode.Should().BeFalse();
        (await answer.Content.ReadAsStringAsync()).Should().Contain(reason);
        (await GymsOfAsync(person)).Should().Equal((_oldGym, !hasLeft));
    }

    [Fact]
    public async Task An_owner_who_opens_a_second_gym_stays_the_same_owner()
    {
        var owner = await AccountSeed.CreateAsync(Factory.Services, UserRole.GymOwner);
        async Task<Guid?> GymIsApprovedAsync()
        {
            using var scope = Factory.Services.CreateScope();
            await scope.ServiceProvider.GetRequiredService<IPublisher>().Publish(new GymApprovedIntegrationEvent(Guid.NewGuid(), owner.Id));
            return (await AccountSeed.FindAsync(Factory.Services, owner.Id))!.OwnerId;
        }

        var first = await GymIsApprovedAsync();
        var second = await GymIsApprovedAsync();

        second.Should().NotBeNull().And.Be(first, "their first gym hangs on it");
        (await GetService<IdentityDbContext>().Owners.CountAsync(company => company.UserId == owner.Id)).Should().Be(1);
    }

    [Fact]
    public async Task A_locked_account_stays_locked_every_time_they_try()
    {
        var person = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainee, account => account.Suspend());
        var phone = CreateTraineeClient(person.Id);

        for (var attempt = 1; attempt <= 3; attempt++)
            (await phone.GetAsync("api/v1/identity/profile")).StatusCode.Should().Be(HttpStatusCode.Unauthorized, $"attempt {attempt}");
    }
}
