namespace GymApp.Modules.Gyms.Shared;

/// <summary>Who at the gym is told about what needs somebody's hand.</summary>
public interface IGymDeskLookup
{
    /// <summary>
    /// The day's work at the desk (trial ending, last session, interested client): every staff member
    /// with a gym role, and the owner too where no receptionist is there to do it.
    /// </summary>
    Task<IReadOnlyList<Guid>> GetDeskUserIdsAsync(Guid gymId, CancellationToken cancellationToken = default);

    /// <summary>What the owner or a manager decides: a story to show, a session objected to.</summary>
    Task<IReadOnlyList<Guid>> GetDecidersAsync(Guid gymId, CancellationToken cancellationToken = default);
}
