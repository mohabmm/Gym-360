using GymApp.Common.Domain;

namespace GymApp.Modules.Billing.IntegrationEvents;

/// <summary>
/// A package that no longer runs changed: it was used up, cancelled, expired, or its price was put right
/// afterwards. It may have been the last thing open between the gym and the member.
/// </summary>
public sealed record PackageClosedIntegrationEvent(Guid PackageId, Guid GymId, Guid MemberId) : IIntegrationEvent;
