using GymApp.Common.Domain;

namespace GymApp.Modules.Progress.IntegrationEvents;

/// <summary>pt.success_stories: a member shared a before/after; the desk reviews it.</summary>
public sealed record SuccessStorySubmittedIntegrationEvent(Guid StoryId, Guid GymId, Guid MemberId) : IIntegrationEvent;

/// <summary>pt.success_stories: staff decided not to show the member's story.</summary>
public sealed record SuccessStoryRejectedIntegrationEvent(Guid StoryId, Guid GymId, Guid MemberId, string? Reason = null) : IIntegrationEvent;

/// <summary>pt.success_stories: a story members could see was taken down by the gym.</summary>
public sealed record SuccessStoryTakenDownIntegrationEvent(Guid StoryId, Guid GymId, Guid MemberId, string? Reason = null) : IIntegrationEvent;

/// <summary>pt.success_stories: staff approved the member's story; it now shows to other members.</summary>
public sealed record SuccessStoryApprovedIntegrationEvent(Guid StoryId, Guid GymId, Guid MemberId) : IIntegrationEvent;
