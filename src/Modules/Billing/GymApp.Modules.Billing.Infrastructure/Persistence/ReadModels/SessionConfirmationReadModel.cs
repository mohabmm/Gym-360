namespace GymApp.Modules.Billing.Infrastructure.Persistence.ReadModels;

/// <summary>Lightweight read model for scheduling.sessions: what the member answered about a session.</summary>
internal sealed class SessionConfirmationReadModel
{
    /// <summary>Scheduling's number for "the member says it did not happen, and the desk has not answered yet".</summary>
    public const int Disputed = 3;

    public Guid Id { get; set; }
    public int MemberConfirmation { get; set; }
}
