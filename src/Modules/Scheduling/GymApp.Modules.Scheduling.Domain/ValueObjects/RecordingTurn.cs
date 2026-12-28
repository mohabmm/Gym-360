using GymApp.Common.Domain;

namespace GymApp.Modules.Scheduling.Domain.ValueObjects;

/// <summary>
/// The coach's turn to record a session for a client. Two different sessions recorded at the same
/// moment both read "one left", so each takes a numbered turn: the second one asking for the same
/// number is refused, looks again and reads what is really left.
/// </summary>
/// <param name="RecordedBefore">Sessions this coach had recorded for the client when asking what is left.</param>
public sealed record RecordingTurn(SessionParticipants Participants, int RecordedBefore)
{
    public Guid Id() => StableId.From(
        $"recorded|{Participants.GymId:N}|{Participants.TrainerId:N}|{Participants.MemberId:N}|{RecordedBefore}");
}
