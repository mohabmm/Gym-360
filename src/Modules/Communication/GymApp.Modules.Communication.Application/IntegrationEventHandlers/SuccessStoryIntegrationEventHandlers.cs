using GymApp.Common.Application.FeatureFlags;
using GymApp.Modules.Communication.Application.Notifications;
using GymApp.Modules.Communication.Domain.Enums;
using GymApp.Modules.Communication.Domain.ValueObjects;
using GymApp.Modules.Gyms.Shared;
using GymApp.Modules.Progress.IntegrationEvents;
using MediatR;

namespace GymApp.Modules.Communication.Application.IntegrationEventHandlers;

/// <summary>pt.success_stories: the owner and managers, who have the page for it, are asked to review a member's new before/after.</summary>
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

        var deciders = await _desk.GetDecidersAsync(e.GymId, cancellationToken);
        if (deciders.Count == 0)
            return;

        var memberName = await _notifier.DisplayNameAsync(e.MemberId, cancellationToken);
        await _notifier.SendAsync(
            new PtNotification(e.GymId, deciders, NotificationType.SuccessStory,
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

/// <summary>pt.success_stories: the member hears what became of their story.</summary>
internal sealed class SuccessStoryApprovedIntegrationEventHandler
    : INotificationHandler<SuccessStoryApprovedIntegrationEvent>,
      INotificationHandler<SuccessStoryRejectedIntegrationEvent>,
      INotificationHandler<SuccessStoryTakenDownIntegrationEvent>
{
    private readonly IFeatureFlagService _featureFlags;
    private readonly PtNotifier _notifier;

    public SuccessStoryApprovedIntegrationEventHandler(IFeatureFlagService featureFlags, PtNotifier notifier)
    {
        _featureFlags = featureFlags;
        _notifier = notifier;
    }

    public Task Handle(SuccessStoryApprovedIntegrationEvent e, CancellationToken cancellationToken) =>
        TellAsync(new ReviewedStory(e.StoryId, e.GymId, e.MemberId, "success_story_approved"), SuccessStoryTexts.ApprovedForMember(), cancellationToken);

    public Task Handle(SuccessStoryRejectedIntegrationEvent e, CancellationToken cancellationToken) =>
        TellAsync(new ReviewedStory(e.StoryId, e.GymId, e.MemberId, "success_story_rejected"), SuccessStoryTexts.RejectedForMember(e.Reason), cancellationToken);

    public Task Handle(SuccessStoryTakenDownIntegrationEvent e, CancellationToken cancellationToken) =>
        TellAsync(new ReviewedStory(e.StoryId, e.GymId, e.MemberId, "success_story_taken_down"), SuccessStoryTexts.TakenDownForMember(e.Reason), cancellationToken);

    private async Task TellAsync(ReviewedStory story, NotificationText text, CancellationToken cancellationToken)
    {
        if (!await _featureFlags.IsEnabledAsync(story.GymId, FeatureKeys.PtSuccessStories, cancellationToken))
            return;

        await _notifier.SendAsync(
            new PtNotification(story.GymId, new[] { story.MemberId }, NotificationType.SuccessStory, text,
                SuccessStorySubmittedIntegrationEventHandler.Data(story.Id, story.GymId, story.Outcome, "/progress/share-story")),
            cancellationToken);
    }

    private readonly record struct ReviewedStory(Guid Id, Guid GymId, Guid MemberId, string Outcome);
}
