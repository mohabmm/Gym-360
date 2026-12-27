using GymApp.Common.Application.Backup;
using Microsoft.Extensions.Logging;
using Quartz;

namespace GymApp.Common.Infrastructure.Backup;

/// <summary>
/// Every half hour: takes the day's database copy if it is due and still missing. A failure is
/// logged as an error and tried again half an hour later; after two hours the backup status turns
/// late (admin site banner, /health/backup).
/// </summary>
[DisallowConcurrentExecution]
public sealed class DailyBackupJob(DailyBackupRunner runner, ILogger<DailyBackupJob> logger) : IJob
{
    /// <summary>On the hour and at half past: 03:30 in Cairo is one of them, summer and winter.</summary>
    public const string EveryHalfHour = "0 0/30 * * * ?";

    public async Task Execute(IJobExecutionContext context)
    {
        try
        {
            if (await runner.RunIfDueAsync(context.CancellationToken))
                logger.LogInformation("Daily database copy taken and read back.");
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            logger.LogError(ex, "Daily database copy FAILED. It is tried again in half an hour.");
        }
    }
}
