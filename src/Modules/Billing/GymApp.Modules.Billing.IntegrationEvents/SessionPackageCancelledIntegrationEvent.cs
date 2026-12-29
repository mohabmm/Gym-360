using GymApp.Common.Domain;

namespace GymApp.Modules.Billing.IntegrationEvents;

/// <summary>The desk cancelled what was left of a member's package. The sessions taken stay counted.</summary>
public sealed record SessionPackageCancelledIntegrationEvent(
    Guid PackageId,
    Guid GymId,
    Guid MemberId,
    Guid TrainerId,
    SessionsCancelled Sessions) : IIntegrationEvent;

/// <param name="Cancelled">Sessions nobody will take any more.</param>
/// <param name="Taken">Sessions that stay counted.</param>
/// <param name="GivenBack">What the member was handed back; 0 when nothing.</param>
public sealed record SessionsCancelled(int Cancelled, int Taken, decimal GivenBack);
