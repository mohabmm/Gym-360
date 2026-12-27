namespace GymApp.Modules.Gyms.Application.Abstractions;

public interface IImportJobScheduler
{
    /// <summary>Runs the import soon, in the background, for the gym whose data it changes.</summary>
    Task EnqueueAsync(Guid gymId, Guid jobId, CancellationToken cancellationToken = default);
}
