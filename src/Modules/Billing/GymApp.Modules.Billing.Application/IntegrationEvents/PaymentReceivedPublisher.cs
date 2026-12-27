using GymApp.Common.Application.Messaging;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.IntegrationEvents;

namespace GymApp.Modules.Billing.Application.IntegrationEvents;

/// <summary>
/// Announces money the desk just took, so Communication can tell the member it was received. Call
/// before SaveChanges, so the event commits with the payment. The import of old records does not
/// call it: nobody wants a notice today for what they paid last year.
/// </summary>
internal static class PaymentReceivedPublisher
{
    public static void Enqueue(IIntegrationEventPublisher publisher, Payment payment) =>
        publisher.Enqueue(new PaymentReceivedIntegrationEvent(
            payment.Id, payment.GymId, payment.MemberId, payment.Amount.Amount));
}
