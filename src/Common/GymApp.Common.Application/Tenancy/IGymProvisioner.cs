namespace GymApp.Common.Application.Tenancy;

/// <summary>
/// Application-layer abstraction for per-gym tenant provisioning. Inserts the
/// gyms_registry row, allocates the next g{N} schema prefix, and creates the
/// per-module schemas + tables for the new gym. The Infrastructure layer
/// supplies the implementation (GymProvisioningService).
/// </summary>
public interface IGymProvisioner
{
    Task<GymRegistration> ProvisionAsync(
        GymProvisioningRequest request,
        CancellationToken cancellationToken = default);

    /// <summary>
    /// Reverses ProvisionAsync: drops the per-gym schemas (g{N}_*) and removes the
    /// gyms_registry row. No-op when the registry row is missing (soft mode or
    /// already-deleted gym).
    /// </summary>
    Task DeprovisionAsync(Guid gymId, CancellationToken cancellationToken = default);

    /// <summary>
    /// The registry keeps its own copy of a gym's name: owners pick from it when they sign in and the
    /// platform searches in it. No-op when the registry row is missing (soft mode).
    /// </summary>
    Task RenameAsync(Guid gymId, string name, CancellationToken cancellationToken = default);
}
