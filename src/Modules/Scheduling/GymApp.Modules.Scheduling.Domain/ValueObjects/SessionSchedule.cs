namespace GymApp.Modules.Scheduling.Domain.ValueObjects;

/// <summary>Gym-local wall-clock date and time a session is booked for, plus its length.</summary>
public sealed record SessionSchedule(DateOnly Date, TimeOnly Time, int DurationMinutes)
{
    private DateTime Start => Date.ToDateTime(Time);

    private DateTime End => Start.AddMinutes(DurationMinutes);

    /// <summary>Both were going on at some moment. One that starts as the other ends does not overlap it.</summary>
    public bool Overlaps(SessionSchedule other) => Start < other.End && other.Start < End;
}
