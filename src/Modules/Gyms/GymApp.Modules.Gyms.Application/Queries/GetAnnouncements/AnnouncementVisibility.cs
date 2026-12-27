using System.Linq.Expressions;
using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Modules.Gyms.Domain.Enums;

namespace GymApp.Modules.Gyms.Application.Queries.GetAnnouncements;

/// <summary>
/// A draft (or a post the desk took down) is the staff's own, and a post written for the coaches or
/// the desk is not for members. The list used to send every announcement to anyone signed in.
/// </summary>
internal static class AnnouncementVisibility
{
    public static Expression<Func<Announcement, bool>> For(GetAnnouncementsQuery request)
    {
        var isStaff = request.Reader == AnnouncementReader.Staff;
        var isTrainer = request.Reader == AnnouncementReader.Trainer;

        return announcement => isStaff
            || (announcement.PublishedAt != null
                && (announcement.TargetAudience == TargetAudience.All
                    || announcement.TargetAudience == TargetAudience.Members
                    || (isTrainer && announcement.TargetAudience == TargetAudience.Trainers)));
    }
}
