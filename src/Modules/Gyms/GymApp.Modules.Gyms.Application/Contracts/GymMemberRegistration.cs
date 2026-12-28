namespace GymApp.Modules.Gyms.Application.Contracts;

/// <summary>A request to register a member in a gym's member directory.</summary>
public sealed record GymMemberRegistration(Guid GymId, Guid MemberId)
{
    /// <summary>Optional caller-supplied number. Must be unique within the gym.</summary>
    public string? PreferredNumber { get; init; }

    public string? Section { get; init; }

    /// <summary>When the member joined, for members brought in from another system; now when null.</summary>
    public DateTime? JoinedAt { get; init; }

    /// <summary>They were not on the member list a moment ago: a freeze from an earlier time here is over.</summary>
    public bool IsJoiningNow { get; init; }
}
