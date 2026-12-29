using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Billing.Domain.ValueObjects;

namespace GymApp.Modules.Billing.Application.Services;

/// <summary>Which package a session that happened is counted in.</summary>
internal static class PackageThatCounts
{
    /// <summary>
    /// Billing hears of a session some seconds after it was recorded. A package cancelled in between still
    /// counts it: the coach could not have recorded it after the cancel.
    /// </summary>
    internal static readonly TimeSpan OnItsWay = TimeSpan.FromMinutes(15);

    /// <summary>The running package with this coach, else the one the desk cancelled a moment ago.</summary>
    public static async Task<SessionPackage?> PackageToCountInAsync(
        this ISessionPackageRepository packages, PackageParticipants pair, CancellationToken cancellationToken) =>
        await packages.GetActiveByMemberAndTrainerAsync(pair, cancellationToken)
        ?? await packages.GetCancelledSinceAsync(pair, DateTime.UtcNow - OnItsWay, cancellationToken);
}
