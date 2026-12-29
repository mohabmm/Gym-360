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
    /// <summary>What the member is charged in the end, already without <see cref="Forgiven"/>.</summary>
    public required decimal Due { get; init; }

    /// <summary>What can still be received for it: also for a package nobody wrote anything about.</summary>
    public decimal Left => Math.Max(0m, Due - Paid);

    /// <summary>What the gym gave back of it, as a plain sum. <see cref="Paid"/> is already without it.</summary>
    public decimal GivenBack { get; init; }

    /// <summary>
    /// The part of a cancelled package's sessions taken that was paid for and then given back too: the
    /// gym's own good will, and not a debt of the member's.
    /// </summary>
    public decimal Forgiven { get; init; }

    public bool IsOwed => State is PackageMoneyState.PartPaid or PackageMoneyState.NotPaid;

    /// <param name="payments">What was recorded for this package, cancelled payments included.</param>
    public static PackageMoney Of(SessionPackage package, IReadOnlyCollection<Payment> payments)
    {
        var counted = payments.Where(p => p.Status == PaymentStatus.Completed).ToList();
        var paid = counted.Sum(p => p.Amount.Amount);
        var givenBack = -counted.Where(p => p.IsGivenBack).Sum(p => p.Amount.Amount);
        // Everything received before any of it went back. What it did not cover stays owed, whatever was given back.
        var coveredOnce = Math.Min(package.AmountDue, paid + givenBack);
        var forgiven = Math.Max(0m, coveredOnce - paid);
        var due = package.AmountDue - forgiven;
        return new PackageMoney(paid, StateOf(package, payments.Count, new Balance(due, paid)))
        {
            Due = due,
            GivenBack = givenBack,
            Forgiven = forgiven,
        };
    }

    private readonly record struct Balance(decimal Due, decimal Paid);

    /// <param name="written">How many payments were ever written down for it, cancelled ones included.</param>
    private static PackageMoneyState StateOf(SessionPackage package, int written, Balance balance)
    {
        if (package.TotalPrice.Amount <= 0m)
            return PackageMoneyState.Free;
        if (balance.Paid >= balance.Due)
            return PackageMoneyState.Paid;
        if (balance.Paid > 0m)
            return PackageMoneyState.PartPaid;

        var deskFollowsIt = package.NotPaidYet || written > 0;
        return deskFollowsIt ? PackageMoneyState.NotPaid : PackageMoneyState.NotRecorded;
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
