using GymApp.Common.Domain;
using GymApp.Modules.Progress.Domain.Enums;
using GymApp.Modules.Progress.Domain.ValueObjects;

namespace GymApp.Modules.Progress.Domain.Entities;

/// <summary>
/// pt.success_stories: a member's before/after from their own progress photos, shared with other
/// members of the gym by their explicit consent (Egypt PDPL). Staff approve it before it shows;
/// the member can withdraw it at any time, which hides it at once.
/// </summary>
public sealed class SuccessStory : Entity
{
    public const int MaxConsentLength = 1000;
    public const int MaxNameLength = 40;

    private SuccessStory() { }

    public Guid UserId { get; private set; }
    public Guid GymId { get; private set; }
    public Guid? TrainerId { get; private set; }
    public ProgressGoalType? Goal { get; private set; }
    public Guid BeforePhotoId { get; private set; }
    public Guid AfterPhotoId { get; private set; }
    public int Weeks { get; private set; }
    public decimal? WeightChangeKg { get; private set; }
    public string? DisplayName { get; private set; }
    public string ConsentText { get; private set; } = string.Empty;
    public DateTime ConsentGrantedAt { get; private set; }
    public SuccessStoryStatus Status { get; private set; }
    public Guid? ModeratedBy { get; private set; }
    public DateTime? ModeratedAt { get; private set; }
    public DateTime? WithdrawnAt { get; private set; }
    public DateTime CreatedAt { get; private set; }

    /// <summary>The member's own story at this gym.</summary>
    public bool IsOwnedBy(Guid userId, Guid gymId) => UserId == userId && GymId == gymId;

    public bool IsLive => Status is SuccessStoryStatus.Pending or SuccessStoryStatus.Approved;

    public static Result<SuccessStory> Submit(SuccessStorySubmission s)
    {
        var photos = CheckPhotos(s);
        if (photos.IsFailure)
            return Result.Failure<SuccessStory>(photos.Error);

        var consent = s.ConsentText.Trim();
        if (consent.Length == 0 || consent.Length > MaxConsentLength)
            return Result.Failure<SuccessStory>(ProgressErrors.StoryConsentRequired);

        return Result.Success(new SuccessStory
        {
            Id = Guid.NewGuid(),
            UserId = s.UserId,
            GymId = s.GymId,
            TrainerId = s.TrainerId,
            Goal = s.Goal,
            BeforePhotoId = s.Before.Id,
            AfterPhotoId = s.After.Id,
            Weeks = WeeksHere(s),
            WeightChangeKg = s.WeightChangeKg,
            DisplayName = Shorten(s.DisplayName),
            ConsentText = consent,
            ConsentGrantedAt = s.NowUtc,
            Status = SuccessStoryStatus.Pending,
            CreatedAt = s.NowUtc,
        });
    }

    public Result Approve(Guid staffId, DateTime nowUtc) => Moderate(SuccessStoryStatus.Approved, staffId, nowUtc);

    public Result Reject(Guid staffId, DateTime nowUtc) => Moderate(SuccessStoryStatus.Rejected, staffId, nowUtc);

    /// <summary>
    /// The gym takes down a story members see. False when they do not see it any more: pressed twice,
    /// or the member took it back first.
    /// </summary>
    public bool TakeDown(Guid staffId, DateTime nowUtc)
    {
        if (Status != SuccessStoryStatus.Approved)
            return false;

        Status = SuccessStoryStatus.Rejected;
        ModeratedBy = staffId;
        ModeratedAt = nowUtc;
        return true;
    }

    /// <summary>The member takes it back (or deletes a photo in it): hidden at once, never shown again.</summary>
    public void Withdraw(DateTime nowUtc)
    {
        if (Status == SuccessStoryStatus.Withdrawn)
            return;
        Status = SuccessStoryStatus.Withdrawn;
        WithdrawnAt = nowUtc;
    }

    public bool Uses(Guid photoId) => BeforePhotoId == photoId || AfterPhotoId == photoId;

    private Result Moderate(SuccessStoryStatus to, Guid staffId, DateTime nowUtc)
    {
        if (Status != SuccessStoryStatus.Pending)
            return Result.Failure(ProgressErrors.StoryNotPending);
        Status = to;
        ModeratedBy = staffId;
        ModeratedAt = nowUtc;
        return Result.Success();
    }

    private static Result CheckPhotos(SuccessStorySubmission s)
    {
        var ownStoredPhotos = s.Before.UserId == s.UserId && s.After.UserId == s.UserId
            && s.Before.HasFile && s.After.HasFile && s.Before.Id != s.After.Id;
        if (!ownStoredPhotos)
            return Result.Failure(ProgressErrors.StoryPhotoNotFound);

        return Result.Success();
    }

    /// <summary>
    /// The nearest number of weeks with this gym from the before photo to the after one. The member says which
    /// is which, so photos of one day, or with days the wrong way round, count none and the story shows none.
    /// </summary>
    private static int WeeksHere(SuccessStorySubmission s)
    {
        if (s.WithGymSince is not { } since)
            return 0;

        var from = Math.Max(s.Before.Date.DayNumber, since.DayNumber);
        return (Math.Max(0, s.After.Date.DayNumber - from) + 3) / 7;
    }

    private static string? Shorten(string? name)
    {
        var trimmed = name?.Trim();
        if (string.IsNullOrEmpty(trimmed))
            return null;
        return trimmed.Length > MaxNameLength ? trimmed[..MaxNameLength] : trimmed;
    }
}
