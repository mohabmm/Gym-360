using GymApp.Common.Domain;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Domain.Errors;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Billing.Domain.ValueObjects;
using GymApp.Modules.Gyms.Shared;

namespace GymApp.Modules.Billing.Application.Commands.SessionPackages;

/// <summary>
/// Who a package may be sold to, and with which coach. The same for every way the desk sells:
/// from the list, quick-assign, and "record payment" for sessions.
/// </summary>
internal sealed class PackageSaleRules
{
    private readonly ISessionPackageRepository _packages;
    private readonly IGymMembershipChecker _gym;
    private readonly IRemovedTrainerLookup _removedCoaches;

    public PackageSaleRules(
        ISessionPackageRepository packages, IGymMembershipChecker gym, IRemovedTrainerLookup removedCoaches)
    {
        _packages = packages;
        _gym = gym;
        _removedCoaches = removedCoaches;
    }

    /// <summary>Money for a person who is not in the gym belongs to nobody on the gym's lists.</summary>
    public async Task<Result> CheckMemberAsync(PackageOwner member, CancellationToken cancellationToken) =>
        await _gym.IsActiveMemberAsync(member.GymId, member.MemberId, cancellationToken)
            ? Result.Success()
            : Result.Failure(BillingErrors.MemberNotInGym);

    /// <summary>The member and the coach are both in the gym.</summary>
    public async Task<Result> CheckPeopleAsync(PackageParticipants asked, CancellationToken cancellationToken)
    {
        var member = await CheckMemberAsync(new PackageOwner(asked.GymId, asked.MemberId), cancellationToken);
        if (member.IsFailure)
            return member;

        return await _removedCoaches.IsRemovedAsync(asked.GymId, asked.TrainerId, cancellationToken)
            ? Result.Failure(BillingErrors.CoachNotInGym)
            : Result.Success();
    }

    /// <summary>
    /// One coach at a time: while the member has sessions left, a new package must be with the
    /// same coach (a renewal). A package with a different coach waits until those sessions are used,
    /// unless their coach left the gym: nobody will ever use those sessions.
    /// </summary>
    public async Task<bool> HasOtherCoachAsync(PackageParticipants asked, CancellationToken cancellationToken)
    {
        if (!await HasSessionsLeftAsync(asked, cancellationToken))
            return false;

        return await _packages.GetActiveByMemberAndTrainerAsync(asked, cancellationToken) is null
            && !await EveryCoachLeftAsync(asked, cancellationToken);
    }

    public Task<bool> HasSessionsLeftAsync(PackageParticipants asked, CancellationToken cancellationToken) =>
        _packages.HasActivePackageAsync(new PackageOwner(asked.GymId, asked.MemberId), DateTime.UtcNow, cancellationToken);

    /// <summary>One free trial per member, ever.</summary>
    public Task<bool> HasUsedTrialAsync(PackageParticipants asked, CancellationToken cancellationToken) =>
        _packages.HasTrialAsync(new PackageOwner(asked.GymId, asked.MemberId), cancellationToken);

    /// <summary>The package this very sale already created minutes ago, see <see cref="RepeatedSale"/>.</summary>
    public Task<SessionPackage?> FindRepeatAsync(
        PackageParticipants soldTo, Func<SessionPackage, bool> isSameSale, CancellationToken cancellationToken) =>
        RepeatedSale.FindAsync(_packages, soldTo, isSameSale, cancellationToken);

    /// <summary>Whether the package a payment is for was sold to that member.</summary>
    public async Task<bool> IsTheirPackageAsync(PackageOwner member, Guid packageId, CancellationToken cancellationToken) =>
        await _packages.GetByIdAsync(packageId, cancellationToken) is { } package
        && new PackageOwner(package.GymId, package.MemberId) == member;

    private async Task<bool> EveryCoachLeftAsync(PackageParticipants asked, CancellationToken cancellationToken)
    {
        var coaches = (await _packages.GetByMemberAsync(asked.GymId, asked.MemberId, cancellationToken))
            .Where(HasSessionsLeft)
            .Select(p => p.TrainerId)
            .Distinct()
            .ToList();

        foreach (var coach in coaches)
        {
            if (!await _removedCoaches.IsRemovedAsync(asked.GymId, coach, cancellationToken))
                return false;
        }

        return coaches.Count > 0;
    }

    private static bool HasSessionsLeft(SessionPackage package) =>
        package.Status == PackageStatus.Active && package.RemainingSessions > 0;
}
