using GymApp.Common.Application.Abstractions;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Application.Services;
using GymApp.Modules.Billing.Application.Queries.FinishedPackages;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Identity.Shared;

namespace GymApp.Modules.Billing.Application.Queries.PtReports;

internal sealed class GetNotConvertedTrialsQueryHandler
    : IQueryHandler<GetNotConvertedTrialsQuery, IReadOnlyList<NotConvertedTrialDto>>
{
    private readonly ISessionPackageRepository _packages;
    private readonly IUserProfileLookup _profiles;
    private readonly IFeatureFlagService _featureFlags;
    private readonly IDateTimeProvider _clock;

    public GetNotConvertedTrialsQueryHandler(
        ISessionPackageRepository packages,
        IUserProfileLookup profiles,
        IFeatureFlagService featureFlags,
        IDateTimeProvider clock)
    {
        _packages = packages;
        _profiles = profiles;
        _featureFlags = featureFlags;
        _clock = clock;
    }

    public async Task<Result<IReadOnlyList<NotConvertedTrialDto>>> Handle(
        GetNotConvertedTrialsQuery request, CancellationToken cancellationToken)
    {
        if (!await _featureFlags.IsEnabledAsync(request.GymId, FeatureKeys.PtTrialEndAlerts, cancellationToken))
            return Result.Failure<IReadOnlyList<NotConvertedTrialDto>>(FeatureFlagErrors.FeatureDisabled(FeatureKeys.PtTrialEndAlerts));

        var packages = await _packages.GetByGymWithUsageAsync(request.GymId, cancellationToken);
        var trials = PtMetricsCalculator.NotConverted(PtFacts.Packages(packages), _clock.UtcNow);

        var people = await _profiles.GetProfilesAsync(
            trials.SelectMany(t => new[] { t.MemberId, t.TrainerId }).Distinct(), cancellationToken);

        IReadOnlyList<NotConvertedTrialDto> result = trials
            .Select(t => new NotConvertedTrialDto(
                t.PackageId,
                t.MemberId,
                people.FullNameOf(t.MemberId),
                t.TrainerId,
                people.FullNameOf(t.TrainerId),
                t.TrialStartedAtUtc,
                t.FinishedAtUtc,
                t.DaysSinceFinished,
                t.ConversionWindowClosed,
                people.GetValueOrDefault(t.MemberId)?.PhoneNumber))
            .ToList();

        return Result.Success(result);
    }
}
