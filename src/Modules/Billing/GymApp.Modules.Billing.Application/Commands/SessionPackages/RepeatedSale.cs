using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Billing.Domain.ValueObjects;

namespace GymApp.Modules.Billing.Application.Commands.SessionPackages;

/// <summary>
/// The desk's sale was saved but the phone timed out, so the app offers the sale again and
/// reception repeats it. The same sale to the same member with the same coach, minutes after the
/// first, is that first sale sent again: the handlers answer with the package already saved and
/// create no second package and no second payment. Shared by the template assign and the
/// quick-assign, where the "no package while sessions are left" rule used to be the only thing
/// that stopped the duplicate, until same-coach renewals were allowed.
/// </summary>
internal static class RepeatedSale
{
    /// <summary>A repeat this soon after the first is the same sale again, not a second one.</summary>
    internal static readonly TimeSpan Window = TimeSpan.FromMinutes(10);

    /// <summary>
    /// The package the first attempt saved, if any. A package already used up or expired is never
    /// it: answering with one would leave the member with no sessions for a sale that was paid.
    /// </summary>
    public static async Task<SessionPackage?> FindAsync(
        ISessionPackageRepository packages,
        PackageParticipants soldTo,
        Func<SessionPackage, bool> isSameSale,
        CancellationToken cancellationToken)
    {
        var justSold = await packages.GetSoldSinceAsync(soldTo, DateTime.UtcNow - Window, cancellationToken);
        return justSold.FirstOrDefault(p => p.Status == PackageStatus.Active && isSameSale(p));
    }
}
