using GymApp.Common.Domain;

namespace GymApp.Modules.Gyms.IntegrationEvents;

/// <summary>A member deleted the account from the app.</summary>
public sealed record MemberDeletedAccountIntegrationEvent(Guid GymId, Guid MemberId) : IIntegrationEvent
{
    /// <summary>They still have sessions or owe money, so the gym keeps them on its list until that is closed.</summary>
    public bool StaysOnTheList { get; init; }
}
