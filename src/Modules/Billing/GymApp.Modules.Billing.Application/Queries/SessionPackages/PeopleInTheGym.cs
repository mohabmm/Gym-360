using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Gyms.Shared;

namespace GymApp.Modules.Billing.Application.Queries.SessionPackages;

/// <summary>
/// Reception and the coaches call people from their package lists about the next package. Someone
/// the gym removed stayed on them, and opening them said "member not found". Asked for by name
/// (one member's packages), what they bought is still on record.
/// </summary>
internal static class PeopleInTheGym
{
    public static async Task<IReadOnlyList<SessionPackage>> OnlyTheirsAsync(
        this IGymMembershipChecker gym, Guid gymId, IEnumerable<SessionPackage> packages, CancellationToken cancellationToken)
    {
        var members = (await gym.GetMemberIdsAsync(gymId, cancellationToken)).ToHashSet();
        return packages.Where(p => members.Contains(p.MemberId)).ToList();
    }
}
