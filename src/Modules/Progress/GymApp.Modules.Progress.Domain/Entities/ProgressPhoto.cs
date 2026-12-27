using GymApp.Common.Domain;
using GymApp.Modules.Progress.Domain.DomainEvents;
using GymApp.Modules.Progress.Domain.Enums;
using GymApp.Modules.Progress.Domain.ValueObjects;

namespace GymApp.Modules.Progress.Domain.Entities;

public sealed class ProgressPhoto : Entity
{
    private const int HoursAheadOfUtc = 14;

    private ProgressPhoto() { }

    private ProgressPhoto(Guid id) : base(id) { }

    public Guid UserId { get; private set; }
    public Guid GymId { get; private set; }
    public string PhotoUrl { get; private set; } = default!;
    public string ThumbnailUrl { get; private set; } = default!;
    public PhotoAngle Angle { get; private set; }
    public DateOnly Date { get; private set; }
    public bool IsSharedWithTrainer { get; private set; }
    public string? Notes { get; private set; }
    public DateTime CreatedAt { get; private set; }

    /// <summary>Where the image file is stored (IMediaStorage); null for legacy rows that only hold a URL.</summary>
    public string? StorageKey { get; private set; }

    /// <summary>The app reads the image from here; access is checked by the endpoint.</summary>
    public string FilePath => $"api/v1/progress/photos/{Id}/file";

    public static Result<ProgressPhoto> Create(Guid userId, Guid gymId, ProgressPhotoDetails details)
    {
        var photo = new ProgressPhoto(Guid.NewGuid())
        {
            UserId = userId,
            GymId = gymId,
            PhotoUrl = details.PhotoUrl,
            ThumbnailUrl = details.ThumbnailUrl,
            Angle = details.Angle,
            Date = details.Date,
            IsSharedWithTrainer = details.IsSharedWithTrainer,
            Notes = details.Notes,
            CreatedAt = DateTime.UtcNow
        };

        photo.RaiseDomainEvent(new ProgressPhotoUploadedDomainEvent(photo.Id, userId));

        return Result.Success(photo);
    }

    /// <summary>Links the stored image file; the photo's URLs become the authenticated file endpoint.</summary>
    public void AttachFile(string storageKey)
    {
        StorageKey = storageKey;
        PhotoUrl = FilePath;
        ThumbnailUrl = FilePath;
    }

    /// <summary>The latest day it can be anywhere at that moment: no photo was taken after it.</summary>
    public static DateOnly LatestDay(DateTime utcNow) => DateOnly.FromDateTime(utcNow.AddHours(HoursAheadOfUtc));

    /// <summary>The member corrects the day it was taken.</summary>
    public void TakenOn(DateOnly day)
    {
        Date = day;
    }

    public void ShareWithTrainer()
    {
        IsSharedWithTrainer = true;
    }

    public void UnshareWithTrainer()
    {
        IsSharedWithTrainer = false;
    }
}
