namespace GymApp.Modules.Scheduling.Domain.ValueObjects;

public sealed record MemberLogDetails
{
    /// <summary>1 to 5; null when the member did not rate the session.</summary>
    public int? Rating { get; init; }
    public required int PerceivedExertion { get; init; }
    public string? PersonalNotes { get; init; }
    public string? Discomfort { get; init; }
    /// <summary>1 to 5; null when the member was not asked.</summary>
    public int? Satisfaction { get; init; }
}
