using GymApp.Common.Application.FeatureFlags;
using GymApp.Modules.Communication.Application.Notifications;
using GymApp.Modules.Communication.Domain.Enums;
using GymApp.Modules.Training.IntegrationEvents;
using MediatR;

namespace GymApp.Modules.Communication.Application.IntegrationEventHandlers;

/// <summary>
/// pt.starter_plan: tells the coach when the staff open the monthly programs for a member. The tap opens
/// the member's profile in the trainer app. Skipped for gyms where the flag is OFF.
/// </summary>
internal sealed class StarterPlanIntegrationEventHandlers
    : INotificationHandler<PlanProgramsUnlockedIntegrationEvent>
{
    public const string ProgramsUnlockedType = "plan_programs_unlocked";

    private readonly IFeatureFlagService _featureFlags;
    private readonly PtNotifier _notifier;

    public StarterPlanIntegrationEventHandlers(IFeatureFlagService featureFlags, PtNotifier notifier)
    {
        _featureFlags = featureFlags;
        _notifier = notifier;
    }

    public async Task Handle(PlanProgramsUnlockedIntegrationEvent e, CancellationToken cancellationToken)
    {
        if (!await _featureFlags.IsEnabledAsync(e.GymId, FeatureKeys.PtStarterPlan, cancellationToken))
            return;
        var memberName = await _notifier.DisplayNameAsync(e.TraineeId, cancellationToken);
        await _notifier.SendAsync(
            new PtNotification(e.GymId, new[] { e.TrainerId }, NotificationType.PlanProgramsUnlocked,
                StarterPlanTexts.ProgramsUnlocked(memberName, e.LengthDays),
                CoachScreens.OpeningClient(e.GymId, e.TraineeId, ProgramsUnlockedType)),
            cancellationToken);
    }
}
