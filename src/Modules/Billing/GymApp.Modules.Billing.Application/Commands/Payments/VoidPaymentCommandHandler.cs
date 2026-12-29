using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Application.Abstractions;
using GymApp.Modules.Billing.Application.Services;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Domain.Errors;
using GymApp.Modules.Billing.Domain.Repositories;

namespace GymApp.Modules.Billing.Application.Commands.Payments;

internal sealed class VoidPaymentCommandHandler : ICommandHandler<VoidPaymentCommand>
{
    private readonly PackageTill _till;
    private readonly IPaymentRepository _paymentRepository;
    private readonly IBillingUnitOfWork _unitOfWork;

    public VoidPaymentCommandHandler(PackageTill till, IPaymentRepository paymentRepository, IBillingUnitOfWork unitOfWork)
    {
        _till = till;
        _paymentRepository = paymentRepository;
        _unitOfWork = unitOfWork;
    }

    public Task<Result> Handle(VoidPaymentCommand request, CancellationToken cancellationToken) =>
        SameMoment.RunAsync(() => HandleOnceAsync(request, cancellationToken));

    private async Task<Result> HandleOnceAsync(VoidPaymentCommand request, CancellationToken cancellationToken)
    {
        var payment = await _paymentRepository.GetByIdAsync(request.PaymentId, cancellationToken);
        if (payment is null)
            return Result.Failure(BillingErrors.PaymentNotFound);

        var voided = payment.Void(request.Reason, request.StaffId);
        if (voided.IsFailure)
            return voided;

        var takenOff = await TakeOffPackageAsync(payment, cancellationToken);
        if (takenOff.IsFailure)
            return takenOff;

        _paymentRepository.Update(payment);
        await _unitOfWork.SaveChangesAsync(cancellationToken);
        return Result.Success();
    }

    /// <summary>Money that was given back was paid first: the payment under it cannot go while it stands.</summary>
    private async Task<Result> TakeOffPackageAsync(Payment payment, CancellationToken cancellationToken)
    {
        if (payment is not { Purpose: PaymentPurpose.SessionPackage, ReferenceId: { } packageId }
            || await _till.OpenAsync(payment.GymId, packageId, cancellationToken) is not { } account)
            return Result.Success();

        if (account.Without(payment.Id).Money.Paid < 0m)
            return Result.Failure(BillingErrors.MoneyAlreadyGivenBack);

        account.Package.WriteMoney();
        return Result.Success();
    }
}
