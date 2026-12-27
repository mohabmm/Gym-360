using GymApp.Modules.Gyms.Application.Queries.GetAnnouncements;
using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Modules.Gyms.Domain.Enums;
using GymApp.Modules.Gyms.Domain.ValueObjects;

namespace GymApp.Tests.Application.Gyms;

/// <summary>
/// The member app lists the gym's announcements. It got the drafts too, so a member could read an
/// offer the gym had not put out yet, or one it had taken down.
/// </summary>
public class AnnouncementVisibilityTests
{
    private static readonly Guid Gym = Guid.NewGuid();

    [Theory]
    [InlineData(false, new[] { "Pool is open" })]
    [InlineData(true, new[] { "Pool is open", "Next week's offer", "Old offer" })]
    public void Members_and_coaches_get_what_is_published_and_staff_also_get_drafts(bool isStaff, string[] listed)
    {
        var published = Post("Pool is open");
        published.Publish();
        var scheduled = Post("Next week's offer", DateTime.UtcNow.AddDays(7));
        var takenDown = Post("Old offer");
        takenDown.Publish();
        takenDown.Unpublish();

        var visible = new[] { published, scheduled, takenDown }.AsQueryable()
            .Where(AnnouncementVisibility.For(new GetAnnouncementsQuery(Gym, 1, 20, IncludeDrafts: isStaff)));

        visible.Select(a => a.Title).Should().Equal(listed);
    }

    private static Announcement Post(string title, DateTime? scheduledAt = null) =>
        Announcement.Create(Gym, new AnnouncementDetails
        {
            Title = title, Content = "Details at the desk", Category = AnnouncementCategory.Offer, TargetAudience = TargetAudience.All,
        }, scheduledAt, createdBy: Guid.NewGuid());
}
