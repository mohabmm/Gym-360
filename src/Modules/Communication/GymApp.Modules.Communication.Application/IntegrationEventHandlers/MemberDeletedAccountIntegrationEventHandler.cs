using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Communication.Application.Notifications;
using GymApp.Modules.Communication.Domain.Enums;
using GymApp.Modules.Communication.Domain.ValueObjects;
using GymApp.Modules.Gyms.IntegrationEvents;
using GymApp.Modules.Gyms.Shared;
using MediatR;

namespace GymApp.Modules.Communication.Application.IntegrationEventHandlers;

/// <summary>
/// A member deleted the account: the desk hears it with the sessions that were left, and each coach
/// they still had sessions with.
/// </summary>
internal sealed class MemberDeletedAccountIntegrationEventHandler : INotificationHandler<MemberDeletedAccountIntegrationEvent>
{
    private readonly ISessionsLeftLookup _sessionsLeft;
    private readonly IGymDeskLookup _desk;
    private readonly PtNotifier _notifier;

    public MemberDeletedAccountIntegrationEventHandler(ISessionsLeftLookup sessionsLeft, IGymDeskLookup desk, PtNotifier notifier)
    {
        _sessionsLeft = sessionsLeft;
        _desk = desk;
        _notifier = notifier;
    }

    public async Task Handle(MemberDeletedAccountIntegrationEvent e, CancellationToken cancellationToken)
    {
        var left = await _sessionsLeft.GetAsync(e.GymId, e.MemberId, cancellationToken);
        var memberName = await _notifier.DisplayNameAsync(e.MemberId, cancellationToken);
        var desk = await _desk.GetDeskUserIdsAsync(e.GymId, cancellationToken);
        var coaches = left.Select(l => l.TrainerId).Distinct().Except(desk).ToList();

        var forDesk = e.StaysOnTheList && left.Count == 0
            ? MemberLeftTexts.ForDeskWhenMoneyIsOwed(memberName)
            : MemberLeftTexts.ForDesk(memberName, await WordsAsync(left, cancellationToken));
        await SendAsync(e, desk, forDesk, cancellationToken);
        await SendAsync(e, coaches, MemberLeftTexts.ForCoach(memberName), cancellationToken);
    }

    /// <summary>«3 حصص مع كابتن كريم و 2 حصص تجريبية مع كابتن دينا».</summary>
    private async Task<(string Ar, string En)?> WordsAsync(IReadOnlyList<SessionsLeft> left, CancellationToken cancellationToken)
    {
        if (left.Count == 0)
            return null;

        var each = new List<(string Ar, string En)>();
        foreach (var some in left)
        {
            var coach = await _notifier.DisplayNameAsync(some.TrainerId, cancellationToken);
            each.Add(($"{ArabicCount.Sessions(some.Sessions)}{(some.IsTrial ? " تجريبية" : string.Empty)} مع كابتن {coach}",
                $"{some.Sessions}{(some.IsTrial ? " free trial" : string.Empty)} session{(some.Sessions == 1 ? string.Empty : "s")} with Coach {coach}"));
        }

        return (string.Join(" و", each.Select(w => w.Ar)), string.Join(" and ", each.Select(w => w.En)));
    }

    /// <summary>It opens their page while the gym still has them on its list; after that there is none.</summary>
    private Task SendAsync(
        MemberDeletedAccountIntegrationEvent e, IReadOnlyCollection<Guid> to, NotificationText text, CancellationToken cancellationToken) =>
        to.Count == 0
            ? Task.CompletedTask
            : _notifier.SendAsync(
                new PtNotification(e.GymId, to, NotificationType.MemberNews, text, DataOf(e)),
                cancellationToken);

    private static Dictionary<string, string> DataOf(MemberDeletedAccountIntegrationEvent e)
    {
        var data = new Dictionary<string, string> { ["type"] = "account_deleted", ["gymId"] = e.GymId.ToString() };
        if (e.StaysOnTheList)
            data["memberId"] = e.MemberId.ToString();
        return data;
    }
}
