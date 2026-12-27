using GymApp.Common.Application.Messaging;
using GymApp.Modules.Gyms.Application.DTOs;

namespace GymApp.Modules.Gyms.Application.Queries.GetAnnouncements;

/// <summary>Who is reading the gym's announcements; it decides which ones they get.</summary>
public enum AnnouncementReader
{
    Member,
    Trainer,
    Staff,
}

/// <param name="Reader">Staff also get drafts, and what was written for any audience.</param>
public sealed record GetAnnouncementsQuery(
    Guid GymId,
    int Page,
    int PageSize,
    AnnouncementReader Reader) : IQuery<PagedResponse<AnnouncementDto>>;
