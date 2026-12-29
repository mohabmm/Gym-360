using GymApp.Common.Domain;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Domain.Errors;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Billing.Domain.ValueObjects;
using GymApp.Modules.Gyms.Shared;
using GymApp.Modules.Identity.Shared;

namespace GymApp.Modules.Billing.Application.Commands.SessionPackages;

/// <summary>The id a sale is saved under, or the package its first copy already saved.</summary>
internal sealed record SaleAttempt(Guid PackageId, SessionPackage? AlreadySold);

/// <summary>
/// Who a package may be sold to, and with which coach. The same for every way the desk sells:
/// from the list, quick-assign, and "record payment" for sessions.
/// </summary>
internal sealed class PackageSaleRules
{
    /// <summary>A repeat this soon after the first is the same sale again, not a second one.</summary>
    internal static readonly TimeSpan RepeatWindow = TimeSpan.FromMinutes(10);

    /// <summary>The word Identity has for it (its UserStatus).</summary>
    private const string DeletedAccount = "deleted";

    private readonly ISessionPackageRepository _packages;
    private readonly IGymMembershipChecker _gym;
    private readonly IRemovedTrainerLookup _removedCoaches;
    private readonly IUserProfileLookup _people;

    public PackageSaleRules(
        ISessionPackageRepository packages,
        IGymMembershipChecker gym,
        IRemovedTrainerLookup removedCoaches,
        IUserProfileLookup people)
    {
        _people = people;
        _packages = packages;
        _gym = gym;
        _removedCoaches = removedCoaches;
    }

    /// <summary>Money for a person who is not in the gym belongs to nobody on the gym's lists.</summary>
    public async Task<Result> CheckMemberAsync(PackageOwner member, CancellationToken cancellationToken)
    {
        if (!await _gym.IsActiveMemberAsync(member.GymId, member.MemberId, cancellationToken))
            return Result.Failure(BillingErrors.MemberNotInGym);

        var person = await _people.GetProfileAsync(member.MemberId, cancellationToken);
        return person?.Status == DeletedAccount ? Result.Failure(BillingErrors.MemberDeletedAccount) : Result.Success();
    }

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

        var running = (await _packages.GetByMemberAsync(asked.GymId, asked.MemberId, cancellationToken))
            .Where(p => p.Status == PackageStatus.Active)
            .ToList();
        return !running.Exists(p => p.TrainerId == asked.TrainerId)
            && !await EveryCoachLeftAsync(running, cancellationToken);
    }

    public Task<bool> HasSessionsLeftAsync(PackageParticipants asked, CancellationToken cancellationToken) =>
        _packages.HasActivePackageAsync(new PackageOwner(asked.GymId, asked.MemberId), DateTime.UtcNow, cancellationToken);

    /// <summary>One free trial per member, ever.</summary>
    public Task<bool> HasUsedTrialAsync(PackageParticipants asked, CancellationToken cancellationToken) =>
        _packages.HasTrialAsync(new PackageOwner(asked.GymId, asked.MemberId), cancellationToken);

    /// <summary>
    /// Whether this very sale was saved already, and the id to save it under if not. The desk's sale
    /// was saved but the phone timed out, so the app offers it again and reception repeats it: the
    /// same sale to the same member with the same coach, minutes after the first, is that first one.
    /// </summary>
    public async Task<SaleAttempt> LookUpAsync(PackageSale sale, CancellationToken cancellationToken)
    {
        // Counted before looking for the repeat: a copy saved in between is then found, or asks for the same id.
        var ofMember = await _packages.GetByMemberAsync(sale.SoldTo.GymId, sale.SoldTo.MemberId, cancellationToken);
        var id = sale.PackageId(ofMember.Count(sale.IsSameAs));

        // A package already used up or expired is never the repeat: answering with one would leave
        // the member with no sessions for a sale that was paid.
        var justSold = await _packages.GetSoldSinceAsync(sale.SoldTo, DateTime.UtcNow - RepeatWindow, cancellationToken);
        return new SaleAttempt(id, justSold.FirstOrDefault(p => p.Status == PackageStatus.Active && sale.IsSameAs(p)));
    }

    /// <summary>Whether the package a payment is for was sold to that member.</summary>
    public async Task<bool> IsTheirPackageAsync(PackageOwner member, Guid packageId, CancellationToken cancellationToken) =>
        await _packages.GetByIdAsync(packageId, cancellationToken) is { } package
        && new PackageOwner(package.GymId, package.MemberId) == member;

    private async Task<bool> EveryCoachLeftAsync(List<SessionPackage> running, CancellationToken cancellationToken)
    {
        var coaches = running
            .Where(p => p.RemainingSessions > 0)
            .Select(p => (p.GymId, p.TrainerId))
            .Distinct()
            .ToList();

        foreach (var (gymId, coach) in coaches)
        {
            if (!await _removedCoaches.IsRemovedAsync(gymId, coach, cancellationToken))
                return false;
        }

        return coaches.Count > 0;
    }
}
