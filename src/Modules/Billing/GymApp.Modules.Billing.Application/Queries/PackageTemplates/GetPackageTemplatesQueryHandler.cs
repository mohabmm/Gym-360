using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Application.DTOs;
using GymApp.Modules.Billing.Domain.Repositories;

namespace GymApp.Modules.Billing.Application.Queries.PackageTemplates;

internal sealed class GetPackageTemplatesQueryHandler : IQueryHandler<GetPackageTemplatesQuery, List<PackageTemplateDto>>
{
    private readonly ISessionPackageTemplateRepository _templateRepository;
    private readonly IFeatureFlagService _featureFlags;

    public GetPackageTemplatesQueryHandler(
        ISessionPackageTemplateRepository templateRepository, IFeatureFlagService featureFlags)
    {
        _templateRepository = templateRepository;
        _featureFlags = featureFlags;
    }

    public async Task<Result<List<PackageTemplateDto>>> Handle(GetPackageTemplatesQuery request, CancellationToken cancellationToken)
    {
        var templates = await _templateRepository.GetByGymIdAsync(request.GymId, request.IncludeInactive, cancellationToken);

        // Packages end by date only where the gym switched that on. Elsewhere "valid for 60 days" was a
        // promise nobody kept: whoever buys is not told it, and whoever edits the package keeps the number.
        var saysDays = request.IncludeInactive
            || await _featureFlags.IsEnabledAsync(request.GymId, FeatureKeys.PtAutoExpiry, cancellationToken);

        var dtos = templates.Select(t => new PackageTemplateDto(
            t.Id,
            t.GymId,
            t.Name,
            t.SessionCount,
            t.PricePerSession.Amount,
            t.TotalPrice.Amount,
            t.PricePerSession.Currency,
            t.IsActive,
            t.CreatedAt,
            saysDays ? t.ValidityDays : null)).ToList();

        return Result.Success(dtos);
    }
}
