using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Application.IntegrationEvents;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Domain.Errors;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Billing.Domain.ValueObjects;

namespace GymApp.Modules.Billing.Application.Services;

/// <summary>
/// Writes what the desk sold: the package, the money paid for it, and the notices that go with
/// both. The caller saves, so they are kept together or not at all.
/// </summary>
internal sealed class SaleBook
{
    private readonly ISessionPackageRepository _packages;
    private readonly IPaymentRepository _payments;
    private readonly IIntegrationEventPublisher _notices;

    public SaleBook(
        ISessionPackageRepository packages, IPaymentRepository payments, IIntegrationEventPublisher notices)
    {
        _packages = packages;
        _payments = payments;
        _notices = notices;
    }

    public async Task AddPackageAsync(SessionPackage package, CancellationToken cancellationToken)
    {
        await _packages.AddAsync(package, cancellationToken);
        PackageAssignedPublisher.Enqueue(_notices, package);
    }

    public async Task AddPaymentAsync(Payment payment, CancellationToken cancellationToken)
    {
        await _payments.AddAsync(payment, cancellationToken);
        PaymentReceivedPublisher.Enqueue(_notices, payment);
    }

    /// <summary>
    /// The money for a package just sold, so the income, the member's payments and the coach's sales
    /// say the same as the package. Nothing is written (an empty id) for a free package, or when
    /// the desk did not say how it was paid.
    /// </summary>
    public async Task<Result<Guid>> AddMoneyForAsync(
        SessionPackage package, string? paymentMethod, CancellationToken cancellationToken)
    {
        if (package.TotalPrice.Amount <= 0m || string.IsNullOrWhiteSpace(paymentMethod))
            return Result.Success(Guid.Empty);

        if (ReadMethod(paymentMethod) is not { } method)
            return Result.Failure<Guid>(BillingErrors.InvalidPaymentMethod);

        var payment = Payment.Create(new PaymentDetails
        {
            GymId = package.GymId,
            MemberId = package.MemberId,
            Amount = Money.Create(package.TotalPrice.Amount),
            PaymentMethod = method,
            Purpose = PaymentPurpose.SessionPackage,
            ReceiptNumber = NewReceiptNumber(),
            RecordedBy = package.AssignedBy,
            ReferenceId = package.Id
        });
        await AddPaymentAsync(payment, cancellationToken);
        return Result.Success(payment.Id);
    }

    /// <summary>The money already taken for a package, if it was.</summary>
    public async Task<Payment?> PaymentForAsync(SessionPackage package, CancellationToken cancellationToken) =>
        (await _payments.GetByMemberAsync(package.GymId, package.MemberId, cancellationToken))
        .FirstOrDefault(p => p.ReferenceId == package.Id && p.Status == PaymentStatus.Completed);

    public async Task<bool> HasPaymentAsync(PackageOwner member, Guid paymentId, CancellationToken cancellationToken) =>
        (await _payments.GetByMemberAsync(member.GymId, member.MemberId, cancellationToken))
        .Any(p => p.Id == paymentId);

    // TryParse takes any number ("99"), so the value must also be one of ours.
    public static PaymentMethod? ReadMethod(string text) =>
        Enum.TryParse<PaymentMethod>(text, true, out var method) && Enum.IsDefined(method) ? method : null;

    public static string NewReceiptNumber() =>
        $"RCP-{DateTime.UtcNow:yyyyMMdd}-{Guid.NewGuid().ToString()[..8].ToUpper()}";
}
