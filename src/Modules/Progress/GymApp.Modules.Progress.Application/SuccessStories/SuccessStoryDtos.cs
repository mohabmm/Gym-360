namespace GymApp.Modules.Progress.Application.SuccessStories;

/// <summary>
/// pt.success_stories. The photo URLs point at the authenticated file endpoint; the apps load them
/// with the member's token. DisplayName null = anonymous.
/// </summary>
public sealed record SuccessStoryDto
{
    public required Guid Id { get; init; }
    public required string Status { get; init; }
    public required string? Goal { get; init; }
    public required int Weeks { get; init; }
    public required decimal? WeightChangeKg { get; init; }
    public required string? DisplayName { get; init; }
    public required bool IsSameCoach { get; init; }
    public required string BeforePhotoUrl { get; init; }
    public required string AfterPhotoUrl { get; init; }
    public required DateTime CreatedAt { get; init; }

    /// <summary>For the staff who review it: since when the member is with the gym. Null on every other list.</summary>
    public DateOnly? WithGymSince { get; init; }

    /// <summary>For the staff who review it: sessions taken with a coach here.</summary>
    public int? SessionsTaken { get; init; }
}

/// <summary>Where a story/progress image is and what it is, after the access check.</summary>
public sealed record MediaRef(string StorageKey);
