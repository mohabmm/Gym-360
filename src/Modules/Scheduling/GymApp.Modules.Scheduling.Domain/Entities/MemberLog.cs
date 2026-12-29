using GymApp.Common.Domain;
using GymApp.Modules.Scheduling.Domain.ValueObjects;

namespace GymApp.Modules.Scheduling.Domain.Entities;

public sealed class MemberLog : Entity
{
    private MemberLog() : base() { }

    private MemberLog(Guid id) : base(id) { }

    public Guid SessionId { get; private set; }
    public int? Rating { get; private set; }
    public int PerceivedExertion { get; private set; }
    public string? PersonalNotes { get; private set; }
    public string? Discomfort { get; private set; }
    public int? Satisfaction { get; private set; }
    public DateTime LoggedAt { get; private set; }

    public static MemberLog Create(Guid sessionId, MemberLogDetails details)
    {
        var log = new MemberLog(Guid.NewGuid()) { SessionId = sessionId };
        log.Write(details);
        return log;
    }

    /// <summary>
    /// The member first only tapped how hard it was, and now rates the session or writes a note.
    /// Each is given once: what they already said is never replaced.
    /// </summary>
    internal bool IsCompletedBy(MemberLogDetails details) =>
        (Rating is null && details.Rating is not null)
        || (string.IsNullOrWhiteSpace(PersonalNotes) && !string.IsNullOrWhiteSpace(details.PersonalNotes));

    internal void Complete(MemberLogDetails details) => Write(details with
    {
        Rating = Rating ?? details.Rating,
        Satisfaction = Satisfaction ?? details.Satisfaction,
        PersonalNotes = PersonalNotes ?? details.PersonalNotes,
        Discomfort = Discomfort ?? details.Discomfort,
    });

    private void Write(MemberLogDetails details)
    {
        if (details.Rating is < 1 or > 5)
            throw new ArgumentOutOfRangeException(nameof(details), "Rating must be between 1 and 5.");

        if (details.PerceivedExertion < 1 || details.PerceivedExertion > 10)
            throw new ArgumentOutOfRangeException(nameof(details), "Perceived exertion (RPE) must be between 1 and 10.");

        if (details.Satisfaction is < 1 or > 5)
            throw new ArgumentOutOfRangeException(nameof(details), "Satisfaction must be between 1 and 5.");

        Rating = details.Rating;
        PerceivedExertion = details.PerceivedExertion;
        PersonalNotes = details.PersonalNotes;
        Discomfort = details.Discomfort;
        Satisfaction = details.Satisfaction;
        LoggedAt = DateTime.UtcNow;
    }
}
