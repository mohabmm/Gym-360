using GymApp.Common.Application.Messaging;

namespace GymApp.Modules.Billing.Application.Commands.PackagePayments;

/// <summary>Money as the desk writes it down.</summary>
/// <param name="PaymentId">The number the app gives it before sending: sent again after a lost answer, it is the same money.</param>
public sealed record MoneyReceived(Guid PaymentId, decimal Amount, string PaymentMethod);

/// <summary>A package of a gym, and who at the desk is writing.</summary>
public sealed record PackageAtTheDesk(Guid GymId, Guid PackageId, Guid StaffId);

/// <summary>The member brought money for a package: all that is owed, or a part of it.</summary>
/// <param name="PaidBefore">
/// What the page showed as paid. When more was written down since, the money is not added on top of it
/// unseen. Null: the page did not say.
/// </param>
public sealed record ReceivePackageMoneyCommand(
    PackageAtTheDesk Package, MoneyReceived Money, decimal? PaidBefore) : ICommand<Guid>;

/// <summary>
/// A payment was written down wrongly. It stays in the history with the reason, and what was really
/// received takes its place; nothing does when no money was received at all.
/// </summary>
public sealed record CorrectPackagePaymentCommand(
    PackageAtTheDesk Package, Guid PaymentId, string Reason, MoneyReceived? Instead) : ICommand<Guid>;
