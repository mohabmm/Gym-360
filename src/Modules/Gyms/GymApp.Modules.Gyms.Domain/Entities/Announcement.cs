using GymApp.Common.Domain;
using GymApp.Modules.Gyms.Domain.Enums;
using GymApp.Modules.Gyms.Domain.Events;
using GymApp.Modules.Gyms.Domain.ValueObjects;

namespace GymApp.Modules.Gyms.Domain.Entities;

public sealed class Announcement : Entity
{
    private Announcement() : base() { }

    private Announcement(Guid id) : base(id) { }

    public Guid GymId { get; private set; }
    public string Title { get; private set; } = default!;
    public string Content { get; private set; } = default!;
    public string? ImageUrl { get; private set; }
    public AnnouncementCategory Category { get; private set; }
    public TargetAudience TargetAudience { get; private set; }
    public DateTime? PublishedAt { get; private set; }
    public DateTime? ScheduledAt { get; private set; }

    /// <summary>When people were told about it. Hiding it and showing it again does not tell them twice.</summary>
    public DateTime? NotifiedAt { get; private set; }
    public Guid CreatedBy { get; private set; }

    public static Announcement Create(
        Guid gymId,
        AnnouncementDetails details,
        DateTime? scheduledAt,
        Guid createdBy)
    {
        return new Announcement(Guid.NewGuid())
        {
            GymId = gymId,
            Title = details.Title,
            Content = details.Content,
            ImageUrl = details.ImageUrl,
            Category = details.Category,
            TargetAudience = details.TargetAudience,
            ScheduledAt = scheduledAt,
            CreatedBy = createdBy
        };
    }

    public void Publish()
    {
        PublishedAt = DateTime.UtcNow;
        RaiseDomainEvent(new AnnouncementPublishedDomainEvent(GymId, Id));
    }

    /// <summary>True the first time the announcement is out: that is when people are told.</summary>
    public bool TryMarkNotified()
    {
        if (PublishedAt is null || NotifiedAt is not null)
            return false;

        NotifiedAt = PublishedAt;
        return true;
    }

    public void Unpublish()
    {
        PublishedAt = null;
    }

    public void Update(AnnouncementDetails details)
    {
        Title = details.Title;
        Content = details.Content;
        ImageUrl = details.ImageUrl;
        Category = details.Category;
        TargetAudience = details.TargetAudience;
    }
}
