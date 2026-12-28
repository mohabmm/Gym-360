using GymApp.Common.Application.FeatureFlags;
using GymApp.Modules.Billing.IntegrationEvents;
using GymApp.Modules.Communication.Application.Notifications;
using GymApp.Modules.Communication.Domain.Enums;
using MediatR;

namespace GymApp.Modules.Communication.Application.IntegrationEventHandlers;

/// <summary>
/// The desk opened a package, trial or paid: the member reads how many sessions and with whom, and
/// the coach that they have a client, or a client who goes on.
/// </summary>
internal sealed class SessionPackageAssignedIntegrationEventHandler : INotificationHandler<SessionPackageAssignedIntegrationEvent>
{
    public const string NewClientType = "new_client_assigned";

    private readonly IFeatureFlagService _featureFlags;
    private readonly PtNotifier _notifier;

    public SessionPackageAssignedIntegrationEventHandler(IFeatureFlagService featureFlags, PtNotifier notifier)
    {
        _featureFlags = featureFlags;
        _notifier = notifier;
    }

    public async Task Handle(SessionPackageAssignedIntegrationEvent e, CancellationToken cancellationToken)
    {
        await TellTheMemberAsync(e, cancellationToken);
        await TellTheCoachAsync(e, cancellationToken);
    }

    private async Task TellTheMemberAsync(SessionPackageAssignedIntegrationEvent e, CancellationToken cancellationToken)
    {
        var coachName = await _notifier.DisplayNameAsync(e.TrainerId, cancellationToken);
        var data = new Dictionary<string, string>
        {
            ["type"] = "package_opened",
            ["packageId"] = e.PackageId.ToString(),
            ["gymId"] = e.GymId.ToString(),
        };
        await _notifier.SendAsync(
            new PtNotification(e.GymId, new[] { e.MemberId }, NotificationType.PackageOpened,
                PackageOpenedTexts.ForMember(coachName, e.IsTrial, e.TotalSessions), MemberScreens.Opening(MemberScreens.Packages, data)),
            cancellationToken);
    }

    private async Task TellTheCoachAsync(SessionPackageAssignedIntegrationEvent e, CancellationToken cancellationToken)
    {
        var withStarterPlan = await _featureFlags.IsEnabledAsync(e.GymId, FeatureKeys.PtStarterPlan, cancellationToken);
        var memberName = await _notifier.DisplayNameAsync(e.MemberId, cancellationToken);
        var data = CoachScreens.OpeningClient(e.GymId, e.MemberId, NewClientType);
        data["packageId"] = e.PackageId.ToString();
        await _notifier.SendAsync(
            new PtNotification(e.GymId, new[] { e.TrainerId }, NotificationType.NewClientAssigned,
                PackageOpenedTexts.ForCoach(memberName, new OpenedPackage(e.IsTrial, e.TotalSessions, e.IsAlreadyTheirClient, withStarterPlan)), data),
            cancellationToken);
    }
}
