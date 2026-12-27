using GymApp.Common.Domain;

namespace GymApp.Modules.Training.Domain.Entities;

/// <summary>
/// Training without the coach was removed. Nothing makes these rows any more; the table is still
/// mapped so the old ones can be deleted with a person's account.
/// </summary>
public sealed class RemoteWorkoutConfig : Entity
{
    private RemoteWorkoutConfig() { }

    public Guid TrainerId { get; private set; }
    public Guid ClientId { get; private set; }
    public Guid GymId { get; private set; }
    public bool IsActive { get; private set; }
    public DateTime ActivatedAt { get; private set; }
    public DateTime? DeactivatedAt { get; private set; }
    public string? Reason { get; private set; }
}
