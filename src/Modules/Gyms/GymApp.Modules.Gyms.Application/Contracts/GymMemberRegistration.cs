namespace GymApp.Modules.Gyms.Application.Contracts;

/// <summary>A request to register a member in a gym's member directory.</summary>
/// <param name="JoinedAt">When the member joined, for members brought in from another system; now when null.</param>
/// <param name="PreferredNumber">Optional caller-supplied number. Must be unique within the gym.</param>
public sealed record GymMemberRegistration(
    Guid GymId,
    Guid MemberId,
    string? PreferredNumber,
    string? Section,
    DateTime? JoinedAt = null)
{
    /// <summary>They were not on the member list a moment ago: a freeze from an earlier time here is over.</summary>
    public bool IsJoiningNow { get; init; }
}
