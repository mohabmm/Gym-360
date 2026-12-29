using GymApp.Common.Application.FeatureFlags;
using GymApp.Modules.Billing.IntegrationEvents;
using GymApp.Modules.Communication.Application.Notifications;
using GymApp.Modules.Communication.Domain.Enums;
using MediatR;

namespace GymApp.Modules.Communication.Application.IntegrationEventHandlers;

/// <summary>pt.packages: the desk cancelled what was left of a package sold by mistake. The member and the coach are told once each.</summary>
internal sealed class SessionPackageCancelledIntegrationEventHandler : INotificationHandler<SessionPackageCancelledIntegrationEvent>
{
    private const string Type = "package_cancelled";

    private readonly IFeatureFlagService _featureFlags;
    private readonly PtNotifier _notifier;

    public SessionPackageCancelledIntegrationEventHandler(IFeatureFlagService featureFlags, PtNotifier notifier)
    {
        _featureFlags = featureFlags;
        _notifier = notifier;
    }

    public async Task Handle(SessionPackageCancelledIntegrationEvent e, CancellationToken cancellationToken)
    {
        if (!await _featureFlags.IsEnabledAsync(e.GymId, FeatureKeys.PtPackages, cancellationToken))
            return;

        var data = new Dictionary<string, string>
        {
            ["type"] = Type,
            ["packageId"] = e.PackageId.ToString(),
            ["gymId"] = e.GymId.ToString(),
        };
        var coachName = await _notifier.DisplayNameAsync(e.TrainerId, cancellationToken);
        await _notifier.SendAsync(
            new PtNotification(e.GymId, new[] { e.MemberId }, NotificationType.PackageOpened,
                PackageCancelledTexts.ForMember(coachName, e.Sessions), MemberScreens.Opening(MemberScreens.Packages, data)),
            cancellationToken);

        var memberName = await _notifier.DisplayNameAsync(e.MemberId, cancellationToken);
        await _notifier.SendAsync(
            new PtNotification(e.GymId, new[] { e.TrainerId }, NotificationType.MemberNews,
                PackageCancelledTexts.ForCoach(memberName, e.Sessions), CoachScreens.OpeningClient(e.GymId, e.MemberId, Type)),
            cancellationToken);
    }
}
