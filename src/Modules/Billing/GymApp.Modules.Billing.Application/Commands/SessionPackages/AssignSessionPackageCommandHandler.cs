using GymApp.Common.Application.Errors;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Application.Abstractions;
using GymApp.Modules.Billing.Application.Services;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Errors;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Billing.Domain.ValueObjects;

namespace GymApp.Modules.Billing.Application.Commands.SessionPackages;

internal sealed class AssignSessionPackageCommandHandler : ICommandHandler<AssignSessionPackageCommand, Guid>
{
    private readonly PackageSaleRules _rules;
    private readonly SaleBook _book;
    private readonly ISessionPackageTemplateRepository _templateRepository;
    private readonly IFeatureFlagService _featureFlags;
    private readonly IBillingUnitOfWork _unitOfWork;

    public AssignSessionPackageCommandHandler(
        PackageSaleRules rules,
        SaleBook book,
        ISessionPackageTemplateRepository templateRepository,
        IFeatureFlagService featureFlags,
        IBillingUnitOfWork unitOfWork)
    {
        _rules = rules;
        _book = book;
        _templateRepository = templateRepository;
        _featureFlags = featureFlags;
        _unitOfWork = unitOfWork;
    }

    public async Task<Result<Guid>> Handle(AssignSessionPackageCommand request, CancellationToken cancellationToken)
    {
        if (!await _featureFlags.IsEnabledAsync(request.GymId, FeatureKeys.PtPackages, cancellationToken))
            return Result.Failure<Guid>(FeatureFlagErrors.FeatureDisabled(FeatureKeys.PtPackages));

        var people = await _rules.CheckPeopleAsync(ParticipantsOf(request), cancellationToken);
        if (people.IsFailure)
            return Result.Failure<Guid>(people.Error);

        // The desk repeating the sale after a timeout: the same member, coach and template.
        var alreadySold = await _rules.FindRepeatAsync(
            ParticipantsOf(request), sold => sold.TemplateId == request.TemplateId, cancellationToken);
        if (alreadySold is not null)
            return Result.Success(alreadySold.Id);

        if (await _rules.HasOtherCoachAsync(ParticipantsOf(request), cancellationToken))
            return Result.Failure<Guid>(BillingErrors.CoachAlreadyAssigned);

        var template = await _templateRepository.GetByIdAsync(request.TemplateId, cancellationToken);
        return template is null
            ? Result.Failure<Guid>(BillingErrors.TemplateNotFound)
            : await SellAsync(request, template, cancellationToken);
    }

    private async Task<Result<Guid>> SellAsync(
        AssignSessionPackageCommand request, SessionPackageTemplate template, CancellationToken cancellationToken)
    {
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
            ExpiresAt = await ExpiryAsync(request, template, cancellationToken)
        });

        var paid = await _book.AddMoneyForAsync(package, request.PaymentMethod, cancellationToken);
        if (paid.IsFailure)
            return Result.Failure<Guid>(paid.Error);

        await _book.AddPackageAsync(package, cancellationToken);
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

    private static PackageParticipants ParticipantsOf(AssignSessionPackageCommand request) =>
        new(request.GymId, request.MemberId, request.TrainerId);
}
