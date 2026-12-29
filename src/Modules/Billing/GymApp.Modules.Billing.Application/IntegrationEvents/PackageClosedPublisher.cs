using GymApp.Common.Application.Messaging;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.IntegrationEvents;

namespace GymApp.Modules.Billing.Application.IntegrationEvents;

/// <summary>Call after a change to a package and before SaveChanges, so both are kept together.</summary>
internal static class PackageClosedPublisher
{
    public static void EnqueueIfClosed(IIntegrationEventPublisher publisher, SessionPackage package)
    {
        if (package.Status != PackageStatus.Active)
            publisher.Enqueue(new PackageClosedIntegrationEvent(package.Id, package.GymId, package.MemberId));
    }
}
