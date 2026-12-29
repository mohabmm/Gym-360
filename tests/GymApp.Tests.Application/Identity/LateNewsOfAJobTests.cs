using GymApp.Modules.Gyms.IntegrationEvents;
using GymApp.Modules.Gyms.Shared;
using GymApp.Modules.Identity.Application.Abstractions;
using GymApp.Modules.Identity.Application.IntegrationEvents;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.Repositories;
using Microsoft.Extensions.Logging.Abstractions;

namespace GymApp.Tests.Application.Identity;

/// <summary>
/// "Added to the gym" reaches the account some seconds later. Somebody let go in those seconds got the
/// job back in their account, and their phone was let in again.
/// </summary>
public class LateNewsOfAJobTests
{
    private static readonly Guid Gym = Guid.NewGuid();

    private readonly IUserRepository _users = Substitute.For<IUserRepository>();
    private readonly IIdentityUnitOfWork _unitOfWork = Substitute.For<IIdentityUnitOfWork>();

    private User Known(UserRole role)
    {
        var person = AdminUserManagementTestData.NewUser(role);
        _users.GetByIdAsync(person.Id, Arg.Any<CancellationToken>()).Returns(person);
        return person;
    }

    [Theory]
    [InlineData("Receptionist", true)]
    [InlineData(null, false)]
    public async Task Only_who_still_works_at_the_desk_is_tied_to_the_gym(string? jobNow, bool tied)
    {
        var rana = Known(UserRole.GymStaff);
        var jobs = Substitute.For<IStaffSubRoleResolver>();
        jobs.GetSubRoleAsync(Gym, rana.Id, Arg.Any<CancellationToken>()).Returns(jobNow);

        await new StaffAddedToGymIntegrationEventHandler(_users, _unitOfWork, jobs, NullLogger<StaffAddedToGymIntegrationEventHandler>.Instance)
            .Handle(new StaffAddedToGymIntegrationEvent(Gym, rana.Id, "Receptionist"), CancellationToken.None);

        rana.GymMemberships.Any(m => m.IsActiveAs(Gym, UserRole.GymStaff)).Should().Be(tied);
    }

    [Theory]
    [InlineData(false, true)]
    [InlineData(true, false)]
    public async Task Only_a_coach_the_gym_still_has_is_tied_to_it(bool removed, bool tied)
    {
        var omar = Known(UserRole.Trainer);
        var lookup = Substitute.For<IRemovedTrainerLookup>();
        lookup.IsRemovedAsync(Gym, omar.Id, Arg.Any<CancellationToken>()).Returns(removed);

        await new TrainerAddedToGymIntegrationEventHandler(_users, _unitOfWork, lookup, NullLogger<TrainerAddedToGymIntegrationEventHandler>.Instance)
            .Handle(new TrainerAddedToGymIntegrationEvent(Gym, omar.Id), CancellationToken.None);

        omar.GymMemberships.Any(m => m.IsActiveAs(Gym, UserRole.Trainer)).Should().Be(tied);
    }
}
