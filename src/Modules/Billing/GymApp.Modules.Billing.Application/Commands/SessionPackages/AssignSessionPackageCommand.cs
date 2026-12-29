using GymApp.Common.Application.Messaging;

namespace GymApp.Modules.Billing.Application.Commands.SessionPackages;

public sealed record AssignSessionPackageCommand(
    Guid GymId,
    Guid TrainerId,
    Guid MemberId,
    Guid TemplateId,
    Guid AssignedBy,
    DateTime? ExpiresAt,
    // How the member paid (Cash, Card, BankTransfer, Online). Null: not said, so no money is written.
    string? PaymentMethod = null) : ICommand<Guid>
{
    /// <summary>The desk said the money is still to come, which is more than not saying how it was paid.</summary>
    public bool NotPaidYet { get; init; }

    /// <summary>What was received now, when it is only a part of the price. Null: all of it.</summary>
    public decimal? PaidAmount { get; init; }
}
