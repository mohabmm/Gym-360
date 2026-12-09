using GymApp.Common.Application.FeatureFlags;
using GymApp.Modules.Communication.Application.Notifications;
using GymApp.Modules.Communication.Domain.Enums;
using GymApp.Modules.Gyms.Shared;
using GymApp.Modules.Progress.IntegrationEvents;
using MediatR;

namespace GymApp.Modules.Communication.Application.IntegrationEventHandlers;

/// <summary>pt.success_stories: the desk is asked to review a member's new before/after.</summary>
internal sealed class SuccessStorySubmittedIntegrationEventHandler : INotificationHandler<SuccessStorySubmittedIntegrationEvent>
{
    private readonly IFeatureFlagService _featureFlags;
    private readonly IGymDeskLookup _desk;
    private readonly PtNotifier _notifier;

    public SuccessStorySubmittedIntegrationEventHandler(IFeatureFlagService featureFlags, IGymDeskLookup desk, PtNotifier notifier)
    {
        _featureFlags = featureFlags;
        _desk = desk;
        _notifier = notifier;
    }

    public async Task Handle(SuccessStorySubmittedIntegrationEvent e, CancellationToken cancellationToken)
    {
        if (!await _featureFlags.IsEnabledAsync(e.GymId, FeatureKeys.PtSuccessStories, cancellationToken))
            return;

        var desk = await _desk.GetDeskUserIdsAsync(e.GymId, cancellationToken);
        if (desk.Count == 0)
            return;

        var memberName = await _notifier.DisplayNameAsync(e.MemberId, cancellationToken);
        await _notifier.SendAsync(
            new PtNotification(e.GymId, desk.ToList(), NotificationType.SuccessStory,
                SuccessStoryTexts.SubmittedForStaff(memberName), Data(e.StoryId, e.GymId, "success_story_review")),
            cancellationToken);
    }

    /// <summary>Push data; [route] is the app screen a tap opens (trainee app).</summary>
    internal static Dictionary<string, string> Data(Guid storyId, Guid gymId, string type, string? route = null)
    {
        var data = new Dictionary<string, string>
        {
            ["type"] = type,
            ["storyId"] = storyId.ToString(),
            ["gymId"] = gymId.ToString(),
        };
        if (route is not null)
            data["route"] = route;
        return data;
    }
}

/// <summary>pt.success_stories: the member hears their story is now shown.</summary>
internal sealed class SuccessStoryApprovedIntegrationEventHandler : INotificationHandler<SuccessStoryApprovedIntegrationEvent>
{
    private readonly IFeatureFlagService _featureFlags;
    private readonly PtNotifier _notifier;

    public SuccessStoryApprovedIntegrationEventHandler(IFeatureFlagService featureFlags, PtNotifier notifier)
    {
        _featureFlags = featureFlags;
        _notifier = notifier;
    }

    public async Task Handle(SuccessStoryApprovedIntegrationEvent e, CancellationToken cancellationToken)
    {
        if (!await _featureFlags.IsEnabledAsync(e.GymId, FeatureKeys.PtSuccessStories, cancellationToken))
            return;

        await _notifier.SendAsync(
            new PtNotification(e.GymId, new[] { e.MemberId }, NotificationType.SuccessStory,
                SuccessStoryTexts.ApprovedForMember(),
                SuccessStorySubmittedIntegrationEventHandler.Data(e.StoryId, e.GymId, "success_story_approved", "/progress/share-story")),
            cancellationToken);
    }
}
