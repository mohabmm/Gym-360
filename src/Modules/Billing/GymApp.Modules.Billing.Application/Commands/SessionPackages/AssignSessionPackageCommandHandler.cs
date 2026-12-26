using GymApp.Modules.Billing.Application.IntegrationEvents;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Modules.Billing.Shared;
using GymApp.Common.Application.Errors;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Errors;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Billing.Domain.ValueObjects;
using GymApp.Modules.Billing.Application.Abstractions;

namespace GymApp.Modules.Billing.Application.Commands.SessionPackages;

internal sealed class AssignSessionPackageCommandHandler : ICommandHandler<AssignSessionPackageCommand, Guid>
{
    private readonly ISessionPackageRepository _packageRepository;
    private readonly ISessionPackageTemplateRepository _templateRepository;
    private readonly IFeatureFlagService _featureFlags;
    private readonly IBillingUnitOfWork _unitOfWork;
    private readonly IIntegrationEventPublisher _integrationEvents;

    public AssignSessionPackageCommandHandler(
        ISessionPackageRepository packageRepository,
        ISessionPackageTemplateRepository templateRepository,
        IFeatureFlagService featureFlags,
        IBillingUnitOfWork unitOfWork,
        IIntegrationEventPublisher integrationEvents)
    {
        _packageRepository = packageRepository;
        _templateRepository = templateRepository;
        _featureFlags = featureFlags;
        _unitOfWork = unitOfWork;
        _integrationEvents = integrationEvents;
    }

    public async Task<Result<Guid>> Handle(AssignSessionPackageCommand request, CancellationToken cancellationToken)
    {
        if (!await _featureFlags.IsEnabledAsync(request.GymId, FeatureKeys.PtPackages, cancellationToken))
            return Result.Failure<Guid>(FeatureFlagErrors.FeatureDisabled(FeatureKeys.PtPackages));

        var alreadySold = await FindRepeatedSaleAsync(request, cancellationToken);
        if (alreadySold is not null)
            return Result.Success(alreadySold.Id);

        if (await HasOtherCoachAsync(request, cancellationToken))
            return Result.Failure<Guid>(BillingErrors.CoachAlreadyAssigned);

        var template = await _templateRepository.GetByIdAsync(request.TemplateId, cancellationToken);

        if (template is null)
        {
            return Result.Failure<Guid>(BillingErrors.TemplateNotFound);
        }

        var expiresAt = await ExpiryAsync(request, template, cancellationToken);

        var package = SessionPackage.Create(new SessionPackageDetails
        {
            GymId = request.GymId,
            TrainerId = request.TrainerId,
            MemberId = request.MemberId,
            TemplateId = request.TemplateId,
            Name = template.Name,
            TotalSessions = template.SessionCount,
            PricePerSession = template.PricePerSession,
            TotalPrice = template.TotalPrice,
            AssignedBy = request.AssignedBy,
            ExpiresAt = expiresAt
        });

        await _packageRepository.AddAsync(package, cancellationToken);
        PackageAssignedPublisher.Enqueue(_integrationEvents, package);
        await _unitOfWork.SaveChangesAsync(cancellationToken);

        return Result.Success(package.Id);
    }

    /// <summary>
    /// While pt.auto_expiry is off (default) packages never expire. When it is on, the desk's date
    /// wins, else the package's "valid for N days" counts from today.
    /// </summary>
    private async Task<DateTime?> ExpiryAsync(
        AssignSessionPackageCommand request, SessionPackageTemplate template, CancellationToken cancellationToken)
    {
        if (!await _featureFlags.IsEnabledAsync(request.GymId, FeatureKeys.PtAutoExpiry, cancellationToken))
            return null;
        return request.ExpiresAt ?? (template.ValidityDays is { } days ? DateTime.UtcNow.AddDays(days) : null);
    }

    /// <summary>
    /// The package this very sale already created minutes ago (the desk repeating it after a
    /// timeout): the same member, coach and template, see <see cref="RepeatedSale"/>.
    /// </summary>
    private Task<SessionPackage?> FindRepeatedSaleAsync(AssignSessionPackageCommand request, CancellationToken cancellationToken) =>
        RepeatedSale.FindAsync(
            _packageRepository,
            new PackageParticipants(request.GymId, request.MemberId, request.TrainerId),
            sold => sold.TemplateId == request.TemplateId,
            cancellationToken);

    private Task<bool> HasOtherCoachAsync(AssignSessionPackageCommand request, CancellationToken cancellationToken) =>
        OneCoachAtATime.HasOtherCoachAsync(
            _packageRepository,
            new PackageParticipants(request.GymId, request.MemberId, request.TrainerId),
            cancellationToken);
}
