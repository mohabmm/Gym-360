using GymApp.Common.Application.Errors;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Application.Abstractions;
using GymApp.Modules.Billing.Application.Services;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Domain.Errors;
using GymApp.Modules.Billing.Domain.Repositories;

namespace GymApp.Modules.Billing.Application.Commands.PackagePayments;

internal sealed class CorrectPackagePaymentCommandHandler : ICommandHandler<CorrectPackagePaymentCommand, Guid>
{
    private readonly PackageTill _till;
    private readonly IPaymentRepository _payments;
    private readonly IFeatureFlagService _featureFlags;
    private readonly IBillingUnitOfWork _unitOfWork;

    public CorrectPackagePaymentCommandHandler(
        PackageTill till, IPaymentRepository payments, IFeatureFlagService featureFlags, IBillingUnitOfWork unitOfWork)
    {
        _till = till;
        _payments = payments;
        _featureFlags = featureFlags;
        _unitOfWork = unitOfWork;
    }

    public Task<Result<Guid>> Handle(CorrectPackagePaymentCommand request, CancellationToken cancellationToken) =>
        SameMoment.RunAsync(() => HandleOnceAsync(request, cancellationToken));

    private async Task<Result<Guid>> HandleOnceAsync(CorrectPackagePaymentCommand request, CancellationToken cancellationToken)
    {
        var (gymId, packageId, _) = request.Package;
        if (!await _featureFlags.IsEnabledAsync(gymId, FeatureKeys.PtPackages, cancellationToken))
            return Result.Failure<Guid>(FeatureFlagErrors.FeatureDisabled(FeatureKeys.PtPackages));

        var account = await _till.OpenAsync(gymId, packageId, cancellationToken);
        if (account?.Find(request.PaymentId) is not { } wrong)
            return Result.Failure<Guid>(BillingErrors.PaymentNotFound);

        return wrong.Status == PaymentStatus.Voided
            ? AnswerRepeat(account, request)
            : await CorrectAsync(account, request, cancellationToken);
    }

    /// <summary>The same correction sent again is answered as done; another one on a cancelled payment is not.</summary>
    private static Result<Guid> AnswerRepeat(PackageAccount account, CorrectPackagePaymentCommand request) =>
        request.Instead is null || account.Find(request.Instead.PaymentId) is not null
            ? Result.Success(request.Instead?.PaymentId ?? request.PaymentId)
            : Result.Failure<Guid>(BillingErrors.PaymentAlreadyVoided);

    private async Task<Result<Guid>> CorrectAsync(
        PackageAccount account, CorrectPackagePaymentCommand request, CancellationToken cancellationToken)
    {
        var staffId = request.Package.StaffId;
        var written = await WriteInsteadAsync(account, request, cancellationToken);
        if (written.IsFailure)
            return written;

        // Read again to change it: the account above is read-only.
        var wrong = await _payments.GetByIdAsync(request.PaymentId, cancellationToken);
        var cancelled = wrong!.Void(request.Reason.Trim(), staffId);
        if (cancelled.IsFailure)
            return Result.Failure<Guid>(cancelled.Error);

        account.Package.WriteMoney();
        await _unitOfWork.SaveChangesAsync(cancellationToken);
        return Result.Success(request.Instead?.PaymentId ?? request.PaymentId);
    }

    /// <summary>What takes the wrong one's place: money received, or money given back when that is what it was.</summary>
    private async Task<Result<Guid>> WriteInsteadAsync(
        PackageAccount account, CorrectPackagePaymentCommand request, CancellationToken cancellationToken)
    {
        var rest = account.Without(request.PaymentId);
        // Money that was given back was paid first: the payment under it cannot shrink below it.
        if (rest.Money.Paid + (request.Instead?.Amount ?? 0m) < 0m)
            return Result.Failure<Guid>(BillingErrors.GivenBackMoreThanPaid);

        if (request.Instead is not { } instead)
            return Result.Success(request.PaymentId);

        // It takes the wrong one's place in the day's money too, whenever somebody notices.
        var wrong = account.Find(request.PaymentId)!;
        var entry = new MoneyEntry(instead, request.Package.StaffId) { PaidAt = wrong.PaidAt };
        return wrong.IsGivenBack
            ? await _till.GiveBackAsync(rest, entry, cancellationToken)
            : await _till.TakeAsync(rest, entry, cancellationToken);
    }
}
