using GymApp.Common.Application.Messaging;

namespace GymApp.Modules.Billing.Application.Commands.Payments;

public sealed record VoidPaymentCommand(Guid PaymentId, string Reason) : ICommand
{
    /// <summary>Who at the desk takes it off.</summary>
    public Guid? StaffId { get; init; }
}
