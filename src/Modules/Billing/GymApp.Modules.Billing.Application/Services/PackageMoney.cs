using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Domain.Repositories;

namespace GymApp.Modules.Billing.Application.Services;

internal enum PackageMoneyState
{
    /// <summary>A trial or sessions given away.</summary>
    Free,
    Paid,
    PartPaid,
    NotPaid,

    /// <summary>
    /// Nobody wrote anything about the money: sold before the app asked, by a phone not updated yet,
    /// or brought in from the gym's old records. It may well be paid, so it is not called a debt.
    /// </summary>
    NotRecorded
}

/// <summary>What was paid of a package's price.</summary>
internal sealed record PackageMoney(decimal Paid, PackageMoneyState State)
{
    /// <summary>What can still be received for it: also for a package nobody wrote anything about.</summary>
    public decimal LeftOf(SessionPackage package) => Math.Max(0m, package.TotalPrice.Amount - Paid);

    public bool IsOwed => State is PackageMoneyState.PartPaid or PackageMoneyState.NotPaid;

    /// <param name="payments">What was recorded for this package, cancelled payments included.</param>
    public static PackageMoney Of(SessionPackage package, IReadOnlyCollection<Payment> payments)
    {
        var paid = payments.Where(p => p.Status == PaymentStatus.Completed).Sum(p => p.Amount.Amount);
        var price = package.TotalPrice.Amount;
        if (price <= 0m)
            return new PackageMoney(paid, PackageMoneyState.Free);
        if (paid >= price)
            return new PackageMoney(paid, PackageMoneyState.Paid);
        if (paid > 0m)
            return new PackageMoney(paid, PackageMoneyState.PartPaid);

        var deskFollowsIt = package.NotPaidYet || payments.Count > 0;
        return new PackageMoney(0m, deskFollowsIt ? PackageMoneyState.NotPaid : PackageMoneyState.NotRecorded);
    }
}

/// <summary>Reads <see cref="PackageMoney"/> for the packages of a list.</summary>
internal sealed class PackageMoneyLookup
{
    private readonly IPaymentRepository _payments;

    public PackageMoneyLookup(IPaymentRepository payments) => _payments = payments;

    public async Task<IReadOnlyDictionary<Guid, PackageMoney>> OfAsync(
        IReadOnlyCollection<SessionPackage> packages, CancellationToken cancellationToken)
    {
        if (packages.Count == 0)
            return new Dictionary<Guid, PackageMoney>();

        var payments = (await _payments.GetForPackagesAsync(packages.Select(p => p.Id).ToList(), cancellationToken))
            .ToLookup(p => p.ReferenceId);
        return packages.ToDictionary(p => p.Id, p => PackageMoney.Of(p, payments[p.Id].ToList()));
    }
}
