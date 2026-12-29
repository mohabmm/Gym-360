using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Application.IntegrationEvents;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Domain.Errors;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Billing.Domain.ValueObjects;

namespace GymApp.Modules.Billing.Application.Services;

/// <summary>How a sale was paid. No method: the desk did not say, or it is not paid yet.</summary>
/// <param name="PaymentId">The number the app gave the payment before sending it; null from most screens.</param>
internal sealed record SaleMoney(string? Method, Guid? PaymentId = null)
{
    public bool IsPaid => !string.IsNullOrWhiteSpace(Method);

    /// <summary>What was received now, when it is only a part of the price; null: all of it.</summary>
    public decimal? Received { get; init; }
}

/// <summary>The payment of a sale: just written (and still to be saved), or taken before.</summary>
internal sealed record MoneyTaken(Guid PaymentId, bool IsNew)
{
    public static readonly MoneyTaken None = new(Guid.Empty, IsNew: false);
}

/// <summary>
/// Writes what the desk sold: the package, the money paid for it, and the notices that go with
/// both. The caller saves, so they are kept together or not at all.
/// </summary>
internal sealed class SaleBook
{
    private readonly ISessionPackageRepository _packages;
    private readonly IPaymentRepository _payments;
    private readonly IIntegrationEventPublisher _notices;
    private readonly CoachHandover _handover;

    public SaleBook(
        ISessionPackageRepository packages,
        IPaymentRepository payments,
        IIntegrationEventPublisher notices,
        CoachHandover handover)
    {
        _handover = handover;
        _packages = packages;
        _payments = payments;
        _notices = notices;
    }

    /// <summary>A new sale: the package with its money.</summary>
    public async Task<Result<MoneyTaken>> SellAsync(SessionPackage package, SaleMoney money, CancellationToken cancellationToken)
    {
        var paid = await TakeMoneyForAsync(package, money, cancellationToken);
        if (paid.IsSuccess)
            await AddPackageAsync(package, cancellationToken);
        return paid;
    }

    private async Task AddPackageAsync(SessionPackage package, CancellationToken cancellationToken)
    {
        await _handover.MoveSessionsLeftAsync(
            new PackageParticipants(package.GymId, package.MemberId, package.TrainerId), cancellationToken);
        var before = await _packages.GetByMemberAsync(package.GymId, package.MemberId, cancellationToken);
        await _packages.AddAsync(package, cancellationToken);
        PackageAssignedPublisher.Enqueue(_notices, package, before.Any(p => p.TrainerId == package.TrainerId));
    }

    public async Task AddPaymentAsync(Payment payment, CancellationToken cancellationToken)
    {
        await _payments.AddAsync(payment, cancellationToken);
        PaymentReceivedPublisher.Enqueue(_notices, payment);
    }

    /// <summary>
    /// The sale was sent again after it was saved: this copy may bring the money the first one came
    /// without. Read again to change it: the one found is read-only.
    /// </summary>
    public async Task<Result<MoneyTaken>> TakeMoneyOfRepeatAsync(
        SessionPackage sold, SaleMoney money, CancellationToken cancellationToken) =>
        await TakeMoneyForAsync(await _packages.GetByIdAsync(sold.Id, cancellationToken) ?? sold, money, cancellationToken);

    /// <summary>
    /// The money for a sale, so the income, the member's payments and the coach's sales say the same
    /// as the package. No payment is written for a free package, or when the desk did not say how it
    /// was paid. Money already taken is answered with, never taken twice.
    /// </summary>
    private async Task<Result<MoneyTaken>> TakeMoneyForAsync(
        SessionPackage package, SaleMoney money, CancellationToken cancellationToken)
    {
        var recorded = await PaymentsForAsync(package, cancellationToken);
        if (recorded.Find(p => p.Status == PaymentStatus.Completed) is { } paid)
            return Result.Success(new MoneyTaken(paid.Id, IsNew: false));

        if (!IsMoneyFor(package, money))
            return Result.Success(MoneyTaken.None);

        if (ReadMethod(money.Method!) is not { } method)
            return Result.Failure<MoneyTaken>(BillingErrors.InvalidPaymentMethod);

        var received = money.Received ?? package.TotalPrice.Amount;
        if (received > package.TotalPrice.Amount)
            return Result.Failure<MoneyTaken>(BillingErrors.PaidMoreThanOwed);

        var payment = Payment.Create(new PaymentDetails
        {
            // Copies of one sale sent at the same moment ask for the same id, so one of them is kept.
            Id = money.PaymentId ?? StableId.From($"payment|{package.Id:N}|{recorded.Count}"),
            GymId = package.GymId,
            MemberId = package.MemberId,
            Amount = Money.Create(received),
            PaymentMethod = method,
            Purpose = PaymentPurpose.SessionPackage,
            ReceiptNumber = ReceiptNumber.New(DateTime.UtcNow),
            RecordedBy = package.AssignedBy,
            ReferenceId = package.Id
        });
        package.WriteMoney();
        await AddPaymentAsync(payment, cancellationToken);
        return Result.Success(new MoneyTaken(payment.Id, IsNew: true));
    }

    private static bool IsMoneyFor(SessionPackage package, SaleMoney money) =>
        package.TotalPrice.Amount > 0m && money.IsPaid;

    private async Task<List<Payment>> PaymentsForAsync(SessionPackage package, CancellationToken cancellationToken) =>
        (await _payments.GetByMemberAsync(package.GymId, package.MemberId, cancellationToken))
        .Where(p => p.ReferenceId == package.Id)
        .ToList();

    public async Task<bool> HasPaymentAsync(PackageOwner member, Guid paymentId, CancellationToken cancellationToken) =>
        (await _payments.GetByMemberAsync(member.GymId, member.MemberId, cancellationToken))
        .Any(p => p.Id == paymentId);

    // TryParse takes any number ("99"), so the value must also be one of ours.
    public static PaymentMethod? ReadMethod(string text) =>
        Enum.TryParse<PaymentMethod>(text, true, out var method) && Enum.IsDefined(method) ? method : null;
}
