using GymApp.Modules.Scheduling.Application.Queries;
using GymApp.Modules.Scheduling.Domain.Entities;

namespace GymApp.Modules.Scheduling.Application.Commands;

/// <summary>
/// A requested session time on a trainer's day, padded by the trainer's buffer.
/// Shared by the single and recurring booking commands to detect double bookings.
/// </summary>
internal sealed record BookingWindow(TimeOnly Start, int DurationMinutes, int BufferMinutes)
{
    /// <summary>True when any slot-holding session on the same day overlaps this window.</summary>
    public bool ConflictsWithAny(IEnumerable<Session> existingSessions) =>
        existingSessions.Where(SlotGrid.HoldsSlot).Any(Overlaps);

    // TimeSpan, not TimeOnly: TimeOnly.AddMinutes wraps past midnight, so the end of a late
    // session read as 00:10 and the same hour could be booked twice.
    private bool Overlaps(Session existing)
    {
        var existingStart = existing.ScheduledTime.ToTimeSpan();
        var newStart = Start.ToTimeSpan();
        return newStart < EndOf(existingStart, existing.DurationMinutes)
            && existingStart < EndOf(newStart, DurationMinutes);
    }

    private TimeSpan EndOf(TimeSpan start, int durationMinutes) =>
        start + TimeSpan.FromMinutes(durationMinutes + BufferMinutes);
}
