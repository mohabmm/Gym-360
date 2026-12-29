using GymApp.Common.Domain;
using GymApp.Modules.Identity.Application.Contracts;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.Errors;

namespace GymApp.Modules.Identity.Application.Services;

/// <summary>
/// Stops somebody who no longer works at a gym from signing in or refreshing their token. Before, removing a
/// coach changed only the gym's own data: their account kept an active membership, so sign-in
/// went on issuing tokens for that gym.
///
/// Reception and managers are held to the same: with every job of theirs ended, they are not let in.
///
/// Refused: a coach whose gym (their active membership) removed them; and a coach with no active
/// membership left whose every gym removed them. Not refused: a coach with no gym yet or waiting
/// for approval, a coach with any gym that has not removed them, members and owners.
/// </summary>
internal sealed class RemovedCoachGate
{
    private readonly ICoachGymStanding _standing;

    public RemovedCoachGate(ICoachGymStanding standing)
    {
        _standing = standing;
    }

    /// <summary><see cref="UserErrors.RemovedFromGym"/> when the person may not sign in, otherwise null.</summary>
    public async Task<Error?> CheckAsync(User user, CancellationToken cancellationToken)
    {
        if (user.Role == UserRole.GymStaff)
            return user.GymMemberships.Count > 0 && user.GymMemberships.All(m => !m.IsActive) ? UserErrors.RemovedFromGym : null;

        if (user.Role != UserRole.Trainer)
            return null;

        var gymIds = SignInGymIds(user);
        if (gymIds.Count == 0)
            return null;

        foreach (var gymId in gymIds)
        {
            if (!await _standing.IsRemovedFromGymAsync(gymId, user.Id, cancellationToken))
                return null;
        }

        return UserErrors.RemovedFromGym;
    }

    // The gym the token is issued for (the active membership; at most one, One-Gym rule).
    // With none active: every gym the coach was linked to.
    private static IReadOnlyList<Guid> SignInGymIds(User user)
    {
        var active = GymIds(user.GymMemberships.Where(m => m.IsActive));
        return active.Count > 0 ? active : GymIds(user.GymMemberships);
    }

    private static List<Guid> GymIds(IEnumerable<Domain.ValueObjects.GymMembership> memberships) =>
        memberships.Select(m => m.GymId).Distinct().ToList();
}
