using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Modules.Gyms.Domain.Enums;
using GymApp.Modules.Gyms.Domain.Repositories;
using GymApp.Modules.Gyms.Shared;
using GymApp.Modules.Identity.Shared;

namespace GymApp.Modules.Gyms.Infrastructure.Services;

internal sealed class GymDeskLookup : IGymDeskLookup
{
    private readonly IStaffRoleRepository _staffRoles;
    private readonly IGymOwnerLookup _owners;

    public GymDeskLookup(IStaffRoleRepository staffRoles, IGymOwnerLookup owners)
    {
        _staffRoles = staffRoles;
        _owners = owners;
    }

    public async Task<IReadOnlyList<Guid>> GetDeskUserIdsAsync(Guid gymId, CancellationToken cancellationToken = default)
    {
        var staff = await _staffRoles.GetByGymIdAsync(gymId, cancellationToken);
        return staff.Any(r => r.Role == StaffRoleType.Receptionist)
            ? staff.Select(r => r.UserId).Distinct().ToList()
            : await WithOwnerAsync(gymId, staff, cancellationToken);
    }

    public async Task<IReadOnlyList<Guid>> GetDecidersAsync(Guid gymId, CancellationToken cancellationToken = default)
    {
        var staff = await _staffRoles.GetByGymIdAsync(gymId, cancellationToken);
        return await WithOwnerAsync(gymId, staff.Where(r => r.Role != StaffRoleType.Receptionist), cancellationToken);
    }

    private async Task<IReadOnlyList<Guid>> WithOwnerAsync(Guid gymId, IEnumerable<StaffRole> staff, CancellationToken cancellationToken)
    {
        var people = staff.Select(r => r.UserId);
        return (await _owners.FindOwnerAsync(gymId, cancellationToken) is { } owner ? people.Append(owner) : people).Distinct().ToList();
    }
}
