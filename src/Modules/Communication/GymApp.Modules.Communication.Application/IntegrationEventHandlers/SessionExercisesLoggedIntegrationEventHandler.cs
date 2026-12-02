using System.Globalization;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Modules.Communication.Application.Notifications;
using GymApp.Modules.Communication.Domain.Enums;
using GymApp.Modules.Scheduling.IntegrationEvents;
using MediatR;

namespace GymApp.Modules.Communication.Application.IntegrationEventHandlers;

/// <summary>
/// pt.exercise_progress — tells the member (in-app + push) that their coach logged the session,
/// deep-linking to the session recap.
/// </summary>
internal sealed class SessionExercisesLoggedIntegrationEventHandler
    : INotificationHandler<SessionExercisesLoggedIntegrationEvent>
{
    private readonly IFeatureFlagService _featureFlags;
    private readonly PtNotifier _notifier;

    public SessionExercisesLoggedIntegrationEventHandler(IFeatureFlagService featureFlags, PtNotifier notifier)
    {
        _featureFlags = featureFlags;
        _notifier = notifier;
    }

    public async Task Handle(SessionExercisesLoggedIntegrationEvent e, CancellationToken cancellationToken)
    {
        if (!await _featureFlags.IsEnabledAsync(e.GymId, FeatureKeys.PtExerciseProgress, cancellationToken))
            return;

        var coachName = await _notifier.DisplayNameAsync(e.TrainerId, cancellationToken);
        var data = new Dictionary<string, string>
        {
            ["type"] = "session_recap",
            ["sessionId"] = e.SessionId.ToString(),
            ["gymId"] = e.GymId.ToString(),
            ["exerciseCount"] = e.ExerciseCount.ToString(CultureInfo.InvariantCulture),
            ["route"] = $"/more/exercise-progress/session/{e.SessionId}",
        };

        await _notifier.SendAsync(
            new PtNotification(e.GymId, new[] { e.MemberId }, NotificationType.SessionRecap,
                PtNotificationTexts.SessionRecapReady(coachName), data),
            cancellationToken);
    }
}
