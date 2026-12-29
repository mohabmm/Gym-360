using GymApp.Common.Application.Errors;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Application.Abstractions;
using GymApp.Modules.Billing.Application.Services;
using GymApp.Modules.Billing.Domain.Errors;

namespace GymApp.Modules.Billing.Application.Commands.PackagePayments;

internal sealed class ReceivePackageMoneyCommandHandler : ICommandHandler<ReceivePackageMoneyCommand, Guid>
{
    private readonly PackageTill _till;
    private readonly IFeatureFlagService _featureFlags;
    private readonly IBillingUnitOfWork _unitOfWork;

    public ReceivePackageMoneyCommandHandler(PackageTill till, IFeatureFlagService featureFlags, IBillingUnitOfWork unitOfWork)
    {
        _till = till;
        _featureFlags = featureFlags;
        _unitOfWork = unitOfWork;
    }

    public Task<Result<Guid>> Handle(ReceivePackageMoneyCommand request, CancellationToken cancellationToken) =>
        SameMoment.RunAsync(() => HandleOnceAsync(request, cancellationToken));

    private async Task<Result<Guid>> HandleOnceAsync(ReceivePackageMoneyCommand request, CancellationToken cancellationToken)
    {
        var (gymId, packageId, staffId) = request.Package;
        if (!await _featureFlags.IsEnabledAsync(gymId, FeatureKeys.PtPackages, cancellationToken))
            return Result.Failure<Guid>(FeatureFlagErrors.FeatureDisabled(FeatureKeys.PtPackages));

        var account = await _till.OpenAsync(gymId, packageId, cancellationToken);
        if (account is null)
            return Result.Failure<Guid>(BillingErrors.PackageNotFound);

        // The same money sent again because its answer never reached the desk.
        if (account.Find(request.Money.PaymentId) is { } recorded)
            return Result.Success(recorded.Id);

        if (request.PaidBefore is { } shown && shown != account.Money.Paid)
            return Result.Failure<Guid>(BillingErrors.PackageMoneyChanged);

        var taken = await _till.TakeAsync(account, new MoneyEntry(request.Money, staffId), cancellationToken);
        if (taken.IsSuccess)
            await _unitOfWork.SaveChangesAsync(cancellationToken);
        return taken;
    }
}
