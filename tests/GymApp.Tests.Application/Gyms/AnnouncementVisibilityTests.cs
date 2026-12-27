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
            .Where(AnnouncementVisibility.For(new GetAnnouncementsQuery(Gym, 1, 20, isStaff ? AnnouncementReader.Staff : AnnouncementReader.Member)));

        visible.Select(a => a.Title).Should().Equal(listed);
    }

    // A note for the coaches ("raise your PT sessions this month") reached every member's phone.
    [Theory]
    [InlineData("Member", new[] { "All", "Members" })]
    [InlineData("Trainer", new[] { "All", "Members", "Trainers" })]
    [InlineData("Staff", new[] { "All", "Members", "Trainers", "Staff" })]
    public void A_post_reaches_only_the_people_it_was_written_for(string reader, string[] listed)
    {
        var posts = Enum.GetValues<TargetAudience>().Select(audience => Post(audience.ToString(), audience: audience)).ToList();
        posts.ForEach(p => p.Publish());

        var visible = posts.AsQueryable()
            .Where(AnnouncementVisibility.For(new GetAnnouncementsQuery(Gym, 1, 20, Enum.Parse<AnnouncementReader>(reader))));

        visible.Select(a => a.Title).Should().Equal(listed);
    }

    private static Announcement Post(string title, DateTime? scheduledAt = null, TargetAudience audience = TargetAudience.All) =>
        Announcement.Create(Gym, new AnnouncementDetails
        {
            Title = title, Content = "Details at the desk", Category = AnnouncementCategory.Offer, TargetAudience = audience,
        }, scheduledAt, createdBy: Guid.NewGuid());
}
