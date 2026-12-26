using GymApp.Common.Domain;
using GymApp.Modules.Identity.Application.Contracts;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.Errors;

namespace GymApp.Modules.Identity.Application.Services;

/// <summary>
/// Stops a coach or a member their gym has removed from signing in or refreshing their token.
/// Before, removing someone changed only the gym's own data: their account kept an active
/// membership, so sign-in went on issuing tokens for that gym.
///
/// Coach, refused: a coach whose gym (their active membership) removed them; and a coach with
/// no active membership left whose every gym removed them. Not refused: a coach with no gym yet
/// or waiting for approval, a coach with any gym that has not removed them.
///
/// Member, refused: a member whose gym (their active membership) removed them. Not refused: a
/// member with no gym, a member the gym added back, a member of a gym that never removed them.
///
/// Every other role is never checked.
/// </summary>
internal sealed class RemovedFromGymGate
{
    private readonly ICoachGymStanding _coaches;
    private readonly IMemberGymStanding _members;

    public RemovedFromGymGate(ICoachGymStanding coaches, IMemberGymStanding members)
    {
        _coaches = coaches;
        _members = members;
    }

    /// <summary><see cref="UserErrors.RemovedFromGym"/> when the person may not sign in, otherwise null.</summary>
    public Task<Error?> CheckAsync(User user, CancellationToken cancellationToken) => user.Role switch
    {
        UserRole.Trainer => RefuseIfEveryGymRemovedAsync(
            CoachSignInGymIds(user), gymId => _coaches.IsRemovedFromGymAsync(gymId, user.Id, cancellationToken)),
        UserRole.Trainee => RefuseIfEveryGymRemovedAsync(
            ActiveGymIds(user), gymId => _members.IsRemovedFromGymAsync(gymId, user.Id, cancellationToken)),
        _ => Task.FromResult<Error?>(null)
    };

    private static async Task<Error?> RefuseIfEveryGymRemovedAsync(
        IReadOnlyList<Guid> gymIds, Func<Guid, Task<bool>> isRemovedFrom)
    {
        if (gymIds.Count == 0)
            return null;

        foreach (var gymId in gymIds)
        {
            if (!await isRemovedFrom(gymId))
                return null;
        }

        return UserErrors.RemovedFromGym;
    }

    // The gym the token is issued for (the active membership; at most one, One-Gym rule).
    // With none active: every gym the coach was linked to.
    private static IReadOnlyList<Guid> CoachSignInGymIds(User user)
    {
        var active = ActiveGymIds(user);
        return active.Count > 0 ? active : GymIds(user.GymMemberships);
    }

    private static List<Guid> ActiveGymIds(User user) => GymIds(user.GymMemberships.Where(m => m.IsActive));

    private static List<Guid> GymIds(IEnumerable<Domain.ValueObjects.GymMembership> memberships) =>
        memberships.Select(m => m.GymId).Distinct().ToList();
}
