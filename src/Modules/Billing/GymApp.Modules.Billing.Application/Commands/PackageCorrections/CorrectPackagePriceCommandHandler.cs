using GymApp.Common.Application.Errors;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Application.Abstractions;
using GymApp.Modules.Billing.Application.IntegrationEvents;
using GymApp.Modules.Billing.Application.Services;
using GymApp.Modules.Billing.Domain.Errors;
using GymApp.Modules.Billing.Domain.ValueObjects;

namespace GymApp.Modules.Billing.Application.Commands.PackageCorrections;

internal sealed class CorrectPackagePriceCommandHandler : ICommandHandler<CorrectPackagePriceCommand, Guid>
{
    private readonly PackageTill _till;
    private readonly IFeatureFlagService _featureFlags;
    private readonly IIntegrationEventPublisher _events;
    private readonly IBillingUnitOfWork _unitOfWork;

    public CorrectPackagePriceCommandHandler(
        PackageTill till, IFeatureFlagService featureFlags, IIntegrationEventPublisher events, IBillingUnitOfWork unitOfWork)
    {
        _events = events;
        _till = till;
        _featureFlags = featureFlags;
        _unitOfWork = unitOfWork;
    }

    public Task<Result<Guid>> Handle(CorrectPackagePriceCommand request, CancellationToken cancellationToken) =>
        SameMoment.RunAsync(() => HandleOnceAsync(request, cancellationToken));

    private async Task<Result<Guid>> HandleOnceAsync(CorrectPackagePriceCommand request, CancellationToken cancellationToken)
    {
        var (gymId, packageId, staffId) = request.Package;
        if (!await _featureFlags.IsEnabledAsync(gymId, FeatureKeys.PtPackages, cancellationToken))
            return Result.Failure<Guid>(FeatureFlagErrors.FeatureDisabled(FeatureKeys.PtPackages));

        var account = await _till.OpenAsync(gymId, packageId, cancellationToken);
        if (account is null)
            return Result.Failure<Guid>(BillingErrors.PackageNotFound);

        // Sent again after a lost answer: the price is already this one.
        if (account.Package.TotalPrice.Amount == request.TotalPrice)
            return Result.Success(packageId);

        if (account.Money.Paid > request.TotalPrice)
            return Result.Failure<Guid>(BillingErrors.PriceBelowPaid);

        var corrected = account.Package.CorrectPrice(
            Money.Create(request.TotalPrice), new PackageCorrection(request.Reason.Trim(), staffId));
        if (corrected.IsFailure)
            return Result.Failure<Guid>(corrected.Error);

        PackageClosedPublisher.EnqueueIfClosed(_events, account.Package);
        await _unitOfWork.SaveChangesAsync(cancellationToken);
        return Result.Success(packageId);
    }
}
