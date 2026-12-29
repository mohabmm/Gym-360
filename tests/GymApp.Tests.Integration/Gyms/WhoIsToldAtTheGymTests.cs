using NSubstitute;
using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Modules.Gyms.Domain.Enums;
using GymApp.Modules.Gyms.Domain.Repositories;
using GymApp.Modules.Gyms.Infrastructure.Services;
using GymApp.Modules.Identity.Shared;

namespace GymApp.Tests.Integration.Gyms;

/// <summary>D-40: the owner used to get none of the desk's notices; a small gym without a manager heard nothing.</summary>
public sealed class WhoIsToldAtTheGymTests
{
    private static readonly Guid Gym = Guid.NewGuid();
    private readonly Guid _owner = Guid.NewGuid();
    private readonly Guid _manager = Guid.NewGuid();
    private readonly Guid _reception = Guid.NewGuid();
    private readonly IStaffRoleRepository _staff = Substitute.For<IStaffRoleRepository>();
    private readonly IGymOwnerLookup _owners = Substitute.For<IGymOwnerLookup>();

    private GymDeskLookup Lookup(params (Guid Who, StaffRoleType Role)[] staff)
    {
        _owners.FindOwnerAsync(Gym, Arg.Any<CancellationToken>()).Returns(_owner);
        _staff.GetByGymIdAsync(Gym, Arg.Any<CancellationToken>()).Returns(staff.Select(s => StaffRole.Create(Gym, s.Who, s.Role)).ToList());
        return new GymDeskLookup(_staff, _owners);
    }

    [Fact]
    public async Task With_a_receptionist_the_days_work_goes_to_the_staff_and_decisions_to_who_decides()
    {
        var gym = Lookup((_reception, StaffRoleType.Receptionist), (_manager, StaffRoleType.Manager));

        (await gym.GetDeskUserIdsAsync(Gym)).Should().Equal(_reception, _manager);
        (await gym.GetDecidersAsync(Gym)).Should().Equal(_manager, _owner);
    }

    [Fact]
    public async Task Where_the_owner_is_alone_or_has_only_a_manager_nothing_is_missed()
    {
        (await Lookup().GetDeskUserIdsAsync(Gym)).Should().Equal(_owner);
        (await Lookup((_manager, StaffRoleType.Manager)).GetDeskUserIdsAsync(Gym)).Should().Equal(_manager, _owner);
    }
}
