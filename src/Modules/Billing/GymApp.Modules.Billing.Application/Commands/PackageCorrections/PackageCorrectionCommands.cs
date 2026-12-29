using GymApp.Common.Application.Messaging;
using GymApp.Modules.Billing.Application.Commands.PackagePayments;

namespace GymApp.Modules.Billing.Application.Commands.PackageCorrections;

/// <summary>
/// A package was sold by mistake: what is left of it is cancelled. The sessions taken stay counted, and
/// only they are still to be paid.
/// </summary>
/// <param name="GivenBack">The money the desk hands back; null when none.</param>
/// <param name="SessionsLeft">What the question on the page said would be cancelled. Null: the page did not say.</param>
public sealed record CancelPackageCommand(
    PackageAtTheDesk Package, string Reason, MoneyReceived? GivenBack, int? SessionsLeft) : ICommand<Guid>;

/// <summary>More money of a cancelled package is given back later.</summary>
public sealed record GivePackageMoneyBackCommand(PackageAtTheDesk Package, MoneyReceived Money) : ICommand<Guid>;

/// <summary>Only the total price was typed wrongly: the package goes on with the right one.</summary>
public sealed record CorrectPackagePriceCommand(PackageAtTheDesk Package, decimal TotalPrice, string Reason) : ICommand<Guid>;
