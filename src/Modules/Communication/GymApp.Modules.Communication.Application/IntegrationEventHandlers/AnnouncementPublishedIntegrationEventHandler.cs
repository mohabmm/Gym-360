using GymApp.Common.Application.FeatureFlags;
using GymApp.Modules.Communication.Application.Notifications;
using GymApp.Modules.Communication.Domain.Enums;
using GymApp.Modules.Gyms.IntegrationEvents;
using GymApp.Modules.Gyms.Shared;
using MediatR;

namespace GymApp.Modules.Communication.Application.IntegrationEventHandlers;

/// <summary>Tells the people an announcement is written for (members, coaches, the desk or everyone) that it is out.</summary>
internal sealed class AnnouncementPublishedIntegrationEventHandler
    : INotificationHandler<AnnouncementPublishedIntegrationEvent>
{
    private readonly IFeatureFlagService _featureFlags;
    private readonly IGymMembershipChecker _membershipChecker;
    private readonly IGymDeskLookup _desk;
    private readonly PtNotifier _notifier;

    public AnnouncementPublishedIntegrationEventHandler(
        IFeatureFlagService featureFlags,
        IGymMembershipChecker membershipChecker,
        IGymDeskLookup desk,
        PtNotifier notifier)
    {
        _featureFlags = featureFlags;
        _membershipChecker = membershipChecker;
        _desk = desk;
        _notifier = notifier;
    }

    public async Task Handle(AnnouncementPublishedIntegrationEvent notification, CancellationToken cancellationToken)
    {
        // Notifications of disabled features never run for that gym.
        if (!await _featureFlags.IsEnabledAsync(notification.GymId, FeatureKeys.CommunicationAnnouncements, cancellationToken))
            return;

        await _notifier.SendAsync(
            new PtNotification(
                notification.GymId,
                await ReadersAsync(notification, cancellationToken),
                NotificationType.Announcement,
                NotificationTexts.Announcement(notification.Title),
                new Dictionary<string, string>
                {
                    ["type"] = "announcement",
                    ["route"] = MemberScreens.Announcements,
                    ["announcementId"] = notification.AnnouncementId.ToString(),
                    ["gymId"] = notification.GymId.ToString(),
                }),
            cancellationToken);
    }

    private async Task<IReadOnlyCollection<Guid>> ReadersAsync(
        AnnouncementPublishedIntegrationEvent announcement, CancellationToken cancellationToken) =>
        announcement.Audience switch
        {
            AnnouncementAudiences.Members => await _membershipChecker.GetMemberIdsAsync(announcement.GymId, cancellationToken),
            AnnouncementAudiences.Trainers => await _membershipChecker.GetTrainerIdsAsync(announcement.GymId, cancellationToken),
            AnnouncementAudiences.Staff => await _desk.GetDeskUserIdsAsync(announcement.GymId, cancellationToken),
            _ => await EveryoneAsync(announcement.GymId, cancellationToken),
        };

    private async Task<IReadOnlyCollection<Guid>> EveryoneAsync(Guid gymId, CancellationToken cancellationToken)
    {
        var members = await _membershipChecker.GetMemberIdsAsync(gymId, cancellationToken);
        var trainers = await _membershipChecker.GetTrainerIdsAsync(gymId, cancellationToken);
        var desk = await _desk.GetDeskUserIdsAsync(gymId, cancellationToken);
        return members.Concat(trainers).Concat(desk).ToList();
    }
}
