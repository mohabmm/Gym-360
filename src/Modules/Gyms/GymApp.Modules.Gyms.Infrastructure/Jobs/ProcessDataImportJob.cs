using GymApp.Common.Application.Tenancy;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;
using Quartz;

namespace GymApp.Modules.Gyms.Infrastructure.Jobs;

/// <summary>
/// Runs one uploaded import in the background. In Hard mode the upload's row lives in the gym's own
/// schema, so the work runs in a scope pinned to that gym; without it the job looked in the shared
/// schema, found nothing, and every upload stayed "Pending" for good.
/// </summary>
[DisallowConcurrentExecution]
internal sealed class ProcessDataImportJob : IJob
{
    public const string JobDataKey = "ImportJobId";
    public const string GymDataKey = "GymId";

    private readonly IServiceScopeFactory _scopeFactory;
    private readonly ILogger<ProcessDataImportJob> _logger;

    public ProcessDataImportJob(IServiceScopeFactory scopeFactory, ILogger<ProcessDataImportJob> logger)
    {
        _scopeFactory = scopeFactory;
        _logger = logger;
    }

    public async Task Execute(IJobExecutionContext context)
    {
        var ct = context.CancellationToken;
        var jobId = Guid.Parse(context.MergedJobDataMap.GetString(JobDataKey)!);
        var gymId = Guid.Parse(context.MergedJobDataMap.GetString(GymDataKey)!);

        try
        {
            await RunForGymAsync(gymId, runner => runner.RunAsync(jobId, ct), ct);
        }
        catch (Exception ex)
        {
            _logger.LogError(ex, "DataImport job {JobId} failed.", jobId);

            // A scope of its own: what the failed run left unsaved must not be saved with the failure.
            await RunForGymAsync(gymId, runner => runner.MarkFailedAsync(jobId, ex.Message, ct), ct);
        }
    }

    private async Task RunForGymAsync(Guid gymId, Func<DataImportRunner, Task> work, CancellationToken ct)
    {
        using var scope = _scopeFactory.CreateScope();
        var tenant = scope.ServiceProvider.GetRequiredService<ITenantContextAccessor>();
        if (tenant.IsHardIsolation)
        {
            var gym = await scope.ServiceProvider.GetRequiredService<IGymRegistry>().FindAsync(gymId, ct)
                ?? throw new InvalidOperationException($"Gym {gymId} is not registered.");
            tenant.Set(gym.GymId, gym.SchemaPrefix, isOwnerScope: false);
        }

        await work(scope.ServiceProvider.GetRequiredService<DataImportRunner>());
    }
}
