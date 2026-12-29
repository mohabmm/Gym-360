using GymApp.Common.Application.Messaging;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.IntegrationEvents;

namespace GymApp.Modules.Billing.Application.IntegrationEvents;

/// <summary>Announces that the desk cancelled what was left of a package. Call before SaveChanges, so both are kept together.</summary>
internal static class PackageCancelledPublisher
{
    public static void Enqueue(IIntegrationEventPublisher publisher, SessionPackage package, decimal givenBack) =>
        publisher.Enqueue(new SessionPackageCancelledIntegrationEvent(
            package.Id, package.GymId, package.MemberId, package.TrainerId,
            new SessionsCancelled(package.CancelledSessions, package.UsedSessions, givenBack)));
}
