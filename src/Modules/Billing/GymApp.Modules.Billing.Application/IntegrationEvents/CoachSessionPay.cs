using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Billing.Domain.ValueObjects;

namespace GymApp.Modules.Billing.Application.IntegrationEvents;

/// <summary>A session a coach earned: they trained the member, or the member cancelled too late.</summary>
internal sealed record EarnedSession(Guid GymId, Guid TrainerId, Guid MemberId, Guid SessionId);

internal static class CoachSessionPay
{
    /// <summary>
    /// Records the coach's per-session rate for this session, once: the events that lead here can
    /// be delivered again. A coach with no rate set earns nothing.
    /// </summary>
    public static async Task RecordOnceAsync(
        this ITrainerEarningsRepository earnings, EarnedSession session, CancellationToken cancellationToken)
    {
        var rate = await earnings.GetTrainerRateAsync(session.GymId, session.TrainerId, cancellationToken);
        if (rate is null)
            return;

        var isAlreadyPaid = await earnings.ExistsForSessionAsync(
            session.GymId, session.TrainerId, session.SessionId, cancellationToken);
        if (isAlreadyPaid)
            return;

        await earnings.AddAsync(TrainerEarningsRecord.Create(new TrainerEarningsDetails
        {
            GymId = session.GymId,
            TrainerId = session.TrainerId,
            SessionId = session.SessionId,
            MemberId = session.MemberId,
            RateApplied = rate.Value
        }), cancellationToken);
    }
}
