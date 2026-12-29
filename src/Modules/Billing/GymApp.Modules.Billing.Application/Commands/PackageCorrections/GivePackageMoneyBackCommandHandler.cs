using GymApp.Common.Application.Errors;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Application.Abstractions;
using GymApp.Modules.Billing.Application.Services;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Domain.Errors;

namespace GymApp.Modules.Billing.Application.Commands.PackageCorrections;

internal sealed class GivePackageMoneyBackCommandHandler : ICommandHandler<GivePackageMoneyBackCommand, Guid>
{
    private readonly PackageTill _till;
    private readonly IFeatureFlagService _featureFlags;
    private readonly IBillingUnitOfWork _unitOfWork;

    public GivePackageMoneyBackCommandHandler(PackageTill till, IFeatureFlagService featureFlags, IBillingUnitOfWork unitOfWork)
    {
        _till = till;
        _featureFlags = featureFlags;
        _unitOfWork = unitOfWork;
    }

    public Task<Result<Guid>> Handle(GivePackageMoneyBackCommand request, CancellationToken cancellationToken) =>
        SameMoment.RunAsync(() => HandleOnceAsync(request, cancellationToken));

    private async Task<Result<Guid>> HandleOnceAsync(GivePackageMoneyBackCommand request, CancellationToken cancellationToken)
    {
        var (gymId, packageId, staffId) = request.Package;
        if (!await _featureFlags.IsEnabledAsync(gymId, FeatureKeys.PtPackages, cancellationToken))
            return Result.Failure<Guid>(FeatureFlagErrors.FeatureDisabled(FeatureKeys.PtPackages));

        var account = await _till.OpenAsync(gymId, packageId, cancellationToken);
        if (account is null)
            return Result.Failure<Guid>(BillingErrors.PackageNotFound);

        if (account.Find(request.Money.PaymentId) is { } recorded)
            return Result.Success(recorded.Id);

        if (account.Package.Status != PackageStatus.Cancelled)
            return Result.Failure<Guid>(BillingErrors.PackageNotCancelled);

        var givenBack = await _till.GiveBackAsync(account, new MoneyEntry(request.Money, staffId), cancellationToken);
        if (givenBack.IsSuccess)
            await _unitOfWork.SaveChangesAsync(cancellationToken);
        return givenBack;
    }
}
