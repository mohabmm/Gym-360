using System.Linq.Expressions;
using GymApp.Modules.Gyms.Domain.Entities;

namespace GymApp.Modules.Gyms.Application.Queries.GetAnnouncements;

/// <summary>
/// A draft (or a post the desk took down) is the staff's own. The list used to send every
/// announcement to anyone signed in, so members read posts the gym had not put out.
/// </summary>
internal static class AnnouncementVisibility
{
    public static Expression<Func<Announcement, bool>> For(GetAnnouncementsQuery request) =>
        announcement => request.IncludeDrafts || announcement.PublishedAt != null;
}
