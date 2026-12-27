using GymApp.Common.Application.FeatureFlags;
using GymApp.Modules.Communication.Application.Notifications;
using GymApp.Modules.Communication.Domain.Enums;
using GymApp.Modules.Training.IntegrationEvents;
using MediatR;

namespace GymApp.Modules.Communication.Application.IntegrationEventHandlers;

internal sealed class WorkoutAssignedIntegrationEventHandler : INotificationHandler<WorkoutAssignedIntegrationEvent>
{
    private readonly IFeatureFlagService _featureFlags;
    private readonly PtNotifier _notifier;

    public WorkoutAssignedIntegrationEventHandler(IFeatureFlagService featureFlags, PtNotifier notifier)
    {
        _featureFlags = featureFlags;
        _notifier = notifier;
    }

    public async Task Handle(WorkoutAssignedIntegrationEvent notification, CancellationToken cancellationToken)
    {
        // Notifications of disabled features never run for that gym.
        if (!await _featureFlags.IsEnabledAsync(notification.GymId, FeatureKeys.TrainingWorkouts, cancellationToken))
            return;

        await _notifier.SendAsync(
            new PtNotification(
                notification.GymId,
                new[] { notification.ClientId },
                NotificationType.WorkoutAssigned,
                NotificationTexts.WorkoutAssigned(notification.WorkoutName),
                new Dictionary<string, string>
                {
                    ["type"] = "workout_assigned",
                    ["trainerId"] = notification.TrainerId.ToString(),
                    ["gymId"] = notification.GymId.ToString(),
                    ["workoutName"] = notification.WorkoutName,
                }),
            cancellationToken);
    }
}
