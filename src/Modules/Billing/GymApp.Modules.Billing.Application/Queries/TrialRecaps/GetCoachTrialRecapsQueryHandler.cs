using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Application.Commands.TrialRecaps;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Repositories;

namespace GymApp.Modules.Billing.Application.Queries.TrialRecaps;

internal sealed class GetCoachTrialRecapsQueryHandler
    : IQueryHandler<GetCoachTrialRecapsQuery, IReadOnlyList<SentTrialRecapDto>>
{
    private readonly ISessionPackageRepository _packages;
    private readonly IFeatureFlagService _featureFlags;

    public GetCoachTrialRecapsQueryHandler(ISessionPackageRepository packages, IFeatureFlagService featureFlags)
    {
        _packages = packages;
        _featureFlags = featureFlags;
    }

    public async Task<Result<IReadOnlyList<SentTrialRecapDto>>> Handle(
        GetCoachTrialRecapsQuery request, CancellationToken cancellationToken)
    {
        var gate = await TrialRecapGate.CheckAsync(_featureFlags, request.GymId, cancellationToken);
        if (gate.IsFailure)
            return Result.Failure<IReadOnlyList<SentTrialRecapDto>>(gate.Error);

        var packages = await _packages.GetByTrainerAsync(request.GymId, request.TrainerId, cancellationToken);
        return Result.Success<IReadOnlyList<SentTrialRecapDto>>(
            packages.Where(p => p.RecapSentAt is not null).Select(ToDto).ToList());
    }

    private static SentTrialRecapDto ToDto(SessionPackage trial) => new(
        trial.Id,
        trial.MemberId,
        trial.RecapNote!,
        trial.RecommendedSessions!.Value,
        trial.RecapSentAt!.Value);
}
