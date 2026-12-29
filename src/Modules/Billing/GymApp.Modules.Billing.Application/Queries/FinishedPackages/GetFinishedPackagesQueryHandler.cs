using GymApp.Common.Application.Abstractions;
using GymApp.Common.Application.Errors;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Application.Queries.SessionPackages;
using GymApp.Modules.Billing.Application.Services;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Gyms.Shared;
using GymApp.Modules.Identity.Shared;

namespace GymApp.Modules.Billing.Application.Queries.FinishedPackages;

internal sealed class GetFinishedPackagesQueryHandler
    : IQueryHandler<GetFinishedPackagesQuery, IReadOnlyList<FinishedPackageDto>>
{
    private readonly ISessionPackageRepository _packages;
    private readonly IGymMembershipChecker _gym;
    private readonly IUserProfileLookup _profiles;
    private readonly IFeatureFlagService _featureFlags;
    private readonly IDateTimeProvider _clock;

    public GetFinishedPackagesQueryHandler(
        ISessionPackageRepository packages,
        IGymMembershipChecker gym,
        IUserProfileLookup profiles,
        IFeatureFlagService featureFlags,
        IDateTimeProvider clock)
    {
        _packages = packages;
        _gym = gym;
        _profiles = profiles;
        _featureFlags = featureFlags;
        _clock = clock;
    }

    public async Task<Result<IReadOnlyList<FinishedPackageDto>>> Handle(
        GetFinishedPackagesQuery request, CancellationToken cancellationToken)
    {
        if (!await _featureFlags.IsEnabledAsync(request.GymId, FeatureKeys.PtPackages, cancellationToken))
            return Result.Failure<IReadOnlyList<FinishedPackageDto>>(FeatureFlagErrors.FeatureDisabled(FeatureKeys.PtPackages));

        var packages = await _gym.OnlyTheirsAsync(
            request.GymId, await _packages.GetByGymAsync(request.GymId, cancellationToken), cancellationToken);
        var finished = packages
            .GroupBy(p => p.MemberId)
            .Select(LastPaidIfNothingRuns)
            .OfType<SessionPackage>()
            .OrderByDescending(FinishedAt)
            .ToList();
        var people = await _profiles.GetProfilesAsync(
            finished.SelectMany(p => new[] { p.MemberId, p.TrainerId }).Distinct(), cancellationToken);

        return Result.Success<IReadOnlyList<FinishedPackageDto>>(finished.Select(p => ToDto(p, people)).ToList());
    }

    /// <summary>The member's newest paid package, once no package of any kind has sessions left.</summary>
    private static SessionPackage? LastPaidIfNothingRuns(IEnumerable<SessionPackage> ofMember)
    {
        var all = ofMember.ToList();
        if (all.Exists(p => p is { Status: PackageStatus.Active, RemainingSessions: > 0 }))
            return null;

        // Who had the rest of their last package cancelled stopped with it: they did not finish it.
        var last = all.Where(PackagePurchase.IsPurchase).MaxBy(FinishedAt);
        return last?.Status == PackageStatus.Cancelled ? null : last;
    }

    private static DateTime FinishedAt(SessionPackage p) => p.CancelledAt ?? p.ExhaustedAt ?? p.ExpiresAt ?? p.CreatedAt;

    private FinishedPackageDto ToDto(SessionPackage p, IReadOnlyDictionary<Guid, UserProfileInfo> people) => new()
    {
        PackageId = p.Id,
        MemberId = p.MemberId,
        MemberName = people.FullNameOf(p.MemberId),
        MemberPhone = people.GetValueOrDefault(p.MemberId)?.PhoneNumber,
        TrainerId = p.TrainerId,
        TrainerName = people.FullNameOf(p.TrainerId),
        PackageName = p.Name,
        TotalSessions = p.TotalSessions,
        FinishedAt = FinishedAt(p),
        DaysSinceFinished = (int)Math.Floor((_clock.UtcNow - FinishedAt(p)).TotalDays),
    };
}
