using GymApp.Common.Domain;
using GymApp.Modules.Billing.Application.Commands.PackagePayments;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Domain.Errors;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Billing.Domain.ValueObjects;

namespace GymApp.Modules.Billing.Application.Services;

/// <summary>A package with everything ever written down about its money, cancelled payments included.</summary>
internal sealed record PackageAccount(SessionPackage Package, IReadOnlyList<Payment> Payments)
{
    public PackageMoney Money => PackageMoney.Of(Package, Payments);

    public Payment? Find(Guid paymentId) => Payments.FirstOrDefault(p => p.Id == paymentId);

    /// <summary>The account as it would be had this payment never been written down.</summary>
    public PackageAccount Without(Guid paymentId) =>
        this with { Payments = Payments.Where(p => p.Id != paymentId).ToList() };
}

/// <summary>Money of a package as it goes into its account, and who writes it.</summary>
internal sealed record MoneyEntry(MoneyReceived Money, Guid StaffId)
{
    /// <summary>The day it changed hands; null: now.</summary>
    public DateTime? PaidAt { get; init; }
}

/// <summary>Opens a package's account and writes money into it. The caller saves.</summary>
internal sealed class PackageTill
{
    private readonly ISessionPackageRepository _packages;
    private readonly IPaymentRepository _payments;
    private readonly SaleBook _book;

    public PackageTill(ISessionPackageRepository packages, IPaymentRepository payments, SaleBook book)
    {
        _packages = packages;
        _payments = payments;
        _book = book;
    }

    public async Task<PackageAccount?> OpenAsync(Guid gymId, Guid packageId, CancellationToken cancellationToken)
    {
        var package = await _packages.GetByIdAsync(packageId, cancellationToken);
        return package is null || package.GymId != gymId
            ? null
            : new PackageAccount(package, await _payments.GetForPackagesAsync([packageId], cancellationToken));
    }

    /// <summary>Adds the money to the account; more than what is left of the price is a typing mistake.</summary>
    public Task<Result<Guid>> TakeAsync(PackageAccount account, MoneyEntry entry, CancellationToken cancellationToken) =>
        WriteAsync(account, entry, new Limit(account.Money.Left, BillingErrors.PaidMoreThanOwed), async details =>
        {
            var payment = Payment.Create(details);
            await _book.AddPaymentAsync(payment, cancellationToken);
            return payment;
        });

    /// <summary>
    /// Gives money of a cancelled package back; never more than was paid for it. The member hears of it
    /// with the cancel, not in a notice of its own.
    /// </summary>
    public Task<Result<Guid>> GiveBackAsync(PackageAccount account, MoneyEntry entry, CancellationToken cancellationToken) =>
        WriteAsync(account, entry, new Limit(account.Money.Paid, BillingErrors.GivenBackMoreThanPaid), async details =>
        {
            var payment = Payment.GiveBack(details);
            await _payments.AddAsync(payment, cancellationToken);
            return payment;
        });

    private sealed record Limit(decimal Most, Error WhenMore);

    private static async Task<Result<Guid>> WriteAsync(
        PackageAccount account, MoneyEntry entry, Limit limit, Func<PaymentDetails, Task<Payment>> add)
    {
        if (SaleBook.ReadMethod(entry.Money.PaymentMethod) is not { } method)
            return Result.Failure<Guid>(BillingErrors.InvalidPaymentMethod);

        if (entry.Money.Amount > limit.Most)
            return Result.Failure<Guid>(limit.WhenMore);

        account.Package.WriteMoney();
        var payment = await add(Details(account.Package, entry, method));
        return Result.Success(payment.Id);
    }

    private static PaymentDetails Details(SessionPackage package, MoneyEntry entry, PaymentMethod method) => new()
    {
        Id = entry.Money.PaymentId,
        GymId = package.GymId,
        MemberId = package.MemberId,
        Amount = Money.Create(entry.Money.Amount),
        PaymentMethod = method,
        Purpose = PaymentPurpose.SessionPackage,
        ReceiptNumber = ReceiptNumber.New(DateTime.UtcNow),
        RecordedBy = entry.StaffId,
        ReferenceId = package.Id,
        PaidAt = entry.PaidAt,
    };
}
