using GymApp.Common.Application.Messaging;
using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Modules.Gyms.IntegrationEvents;

namespace GymApp.Modules.Gyms.Application.IntegrationEvents;

/// <summary>
/// Announces an announcement the first time it is out, so Communication can tell the people it is
/// for. Call before SaveChanges, so the event commits with the announcement.
/// </summary>
internal static class AnnouncementPublisher
{
    public static void EnqueueIfFirstOut(IIntegrationEventPublisher publisher, Announcement announcement)
    {
        if (!announcement.TryMarkNotified())
            return;

        publisher.Enqueue(new AnnouncementPublishedIntegrationEvent(
            announcement.GymId, announcement.Id, announcement.Title, announcement.TargetAudience.ToString()));
    }
}
