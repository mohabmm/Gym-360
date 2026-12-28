using System.Security.Cryptography;
using System.Text;

namespace GymApp.Modules.Scheduling.Domain.ValueObjects;

/// <summary>
/// The slot a coach records a session in. Copies of one tap that arrive at the same moment all pass
/// the "already recorded?" check before any of them is saved, so the session's id is worked out from
/// the slot: the database keeps the first and refuses the others.
/// </summary>
/// <param name="TimesReversed">
/// Sessions the desk already reversed in this slot. A reversed session did not happen, so the coach
/// may record the slot again, as another session.
/// </param>
public sealed record QuickLogSlot(SessionParticipants Participants, SessionSchedule Schedule, int TimesReversed)
{
    public Guid SessionId()
    {
        var slot = FormattableString.Invariant(
            $"{Participants.GymId:N}|{Participants.TrainerId:N}|{Participants.MemberId:N}|{Schedule.Date:yyyyMMdd}|{Schedule.Time:HHmmss}|{TimesReversed}");
        return new Guid(SHA256.HashData(Encoding.UTF8.GetBytes(slot)).AsSpan(0, 16));
    }
}
