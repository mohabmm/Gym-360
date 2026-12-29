using GymApp.Modules.Progress.Domain.Enums;

namespace GymApp.Modules.Progress.Domain.ValueObjects;

/// <summary>A photo the member picked for their story: whose it is and the day it was taken.</summary>
public sealed record StoryPhoto(Guid Id, Guid UserId, DateOnly Date, bool HasFile);

/// <summary>pt.success_stories: what the member submits, with the consent text they accepted.</summary>
public sealed record SuccessStorySubmission
{
    public required Guid UserId { get; init; }
    public required Guid GymId { get; init; }
    public Guid? TrainerId { get; init; }
    public ProgressGoalType? Goal { get; init; }
    public required StoryPhoto Before { get; init; }
    public required StoryPhoto After { get; init; }

    /// <summary>
    /// The day the member started at this gym; null when it knows no such day. The photo before may be
    /// older: the gym counts no weeks that were not with it.
    /// </summary>
    public DateOnly? WithGymSince { get; init; }

    /// <summary>Weight change between the two photo dates (from the member's own entries); null if unknown.</summary>
    public decimal? WeightChangeKg { get; init; }

    /// <summary>Shown under the photos: first name + initial, or null to stay anonymous.</summary>
    public string? DisplayName { get; init; }

    public required string ConsentText { get; init; }
    public required DateTime NowUtc { get; init; }
}
