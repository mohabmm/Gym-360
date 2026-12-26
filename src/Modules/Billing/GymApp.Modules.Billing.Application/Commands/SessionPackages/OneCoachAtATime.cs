using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Billing.Domain.ValueObjects;

namespace GymApp.Modules.Billing.Application.Commands.SessionPackages;

/// <summary>
/// One coach at a time: while the member has sessions left, a new package must be with the
/// same coach (a renewal). A package with a different coach waits until those sessions are used.
/// Shared by the template assign and the quick-assign, which used to refuse a same-coach renewal.
/// </summary>
internal static class OneCoachAtATime
{
    public static async Task<bool> HasOtherCoachAsync(
        ISessionPackageRepository packages, PackageParticipants asked, CancellationToken cancellationToken)
    {
        if (!await HasSessionsLeftAsync(packages, asked, cancellationToken))
            return false;

        var withSameCoach = await packages.GetActiveByMemberAndTrainerAsync(asked, cancellationToken);
        return withSameCoach is null;
    }

    public static Task<bool> HasSessionsLeftAsync(
        ISessionPackageRepository packages, PackageParticipants asked, CancellationToken cancellationToken) =>
        packages.HasActivePackageAsync(new PackageOwner(asked.GymId, asked.MemberId), DateTime.UtcNow, cancellationToken);
}
