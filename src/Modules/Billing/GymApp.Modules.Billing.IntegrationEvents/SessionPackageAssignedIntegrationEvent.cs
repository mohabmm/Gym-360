using GymApp.Common.Domain;

namespace GymApp.Modules.Billing.IntegrationEvents;

/// <summary>
/// The desk gave <paramref name="MemberId"/> a session package with <paramref name="TrainerId"/>
/// (trial, free or paid; renewals included). The member and the coach are told; for someone who
/// trained with that coach before (<paramref name="IsAlreadyTheirClient"/>) it is not a new client.
/// </summary>
public sealed record SessionPackageAssignedIntegrationEvent(
    Guid PackageId,
    Guid GymId,
    Guid MemberId,
    Guid TrainerId,
    bool IsTrial,
    string PackageName,
    int TotalSessions,
    bool IsAlreadyTheirClient = false) : IIntegrationEvent;
