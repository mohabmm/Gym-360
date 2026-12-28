using GymApp.Modules.Gyms.Shared;
using GymApp.Modules.Identity.Application.Commands.GiveFirstPassword;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;

namespace GymApp.Modules.Identity.Application.Services;

/// <summary>
/// Whom somebody may give a new password to. It lets the giver into the account, so it goes down
/// only: the desk to members and coaches, a manager also to receptionists, the owner to all the
/// gym's staff, the super admin to owners. Their own is changed in settings, with the current one.
/// </summary>
internal sealed class PasswordReach
{
    private const string Receptionist = "Receptionist";

    private readonly IStaffSubRoleResolver _jobs;

    public PasswordReach(IStaffSubRoleResolver jobs)
    {
        _jobs = jobs;
    }

    public async Task<bool> CoversAsync(PasswordGiver giver, User person, CancellationToken cancellationToken)
    {
        if (person.Status == UserStatus.Deleted || person.Id == giver.UserId)
            return false;

        return giver.GymId is { } gymId
            ? person.GymMemberships.Any(m => m.IsActiveAs(gymId, person.Role)) && await CoversAtGymAsync(giver, person, cancellationToken)
            : giver.Rank == PasswordGiverRank.SuperAdmin && person.Role == UserRole.GymOwner;
    }

    private async Task<bool> CoversAtGymAsync(PasswordGiver giver, User person, CancellationToken cancellationToken) =>
        person.Role switch
        {
            UserRole.Trainee or UserRole.Trainer => true,
            UserRole.GymStaff when giver.Rank == PasswordGiverRank.Owner => true,
            UserRole.GymStaff when giver.Rank == PasswordGiverRank.Manager => await IsReceptionistAsync(giver.GymId!.Value, person, cancellationToken),
            _ => false,
        };

    private async Task<bool> IsReceptionistAsync(Guid gymId, User person, CancellationToken cancellationToken) =>
        await _jobs.GetSubRoleAsync(gymId, person.Id, cancellationToken) == Receptionist;
}
