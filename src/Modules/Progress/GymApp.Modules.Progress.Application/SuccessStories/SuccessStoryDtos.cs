namespace GymApp.Modules.Progress.Application.SuccessStories;

/// <summary>
/// pt.success_stories. The photo URLs point at the authenticated file endpoint; the apps load them
/// with the member's token. DisplayName null = anonymous.
/// </summary>
public sealed record SuccessStoryDto(
    Guid Id,
    string Status,
    string? Goal,
    int Weeks,
    decimal? WeightChangeKg,
    string? DisplayName,
    bool IsSameCoach,
    string BeforePhotoUrl,
    string AfterPhotoUrl,
    DateTime CreatedAt);

/// <summary>Where a story/progress image is and what it is, after the access check.</summary>
public sealed record MediaRef(string StorageKey);
