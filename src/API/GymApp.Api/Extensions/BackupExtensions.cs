using GymApp.Common.Application.Backup;
using GymApp.Common.Infrastructure.Backup;
using Quartz;

namespace GymApp.Api.Extensions;

/// <summary>The daily database copy (Backup:Enabled, on in docker-compose).</summary>
public static class BackupExtensions
{
    internal static bool IsOn(IConfiguration configuration) => configuration.GetValue("Backup:Enabled", false);

    public static void AddDailyBackup(this WebApplicationBuilder builder)
    {
        builder.Services.AddSingleton<IDatabaseBackup, SqlServerDatabaseBackup>();
        builder.Services.AddSingleton<DailyBackupRunner>();

        if (!IsOn(builder.Configuration))
            return;

        builder.Services.AddQuartz(q =>
        {
            var jobKey = new JobKey(nameof(DailyBackupJob));
            q.AddJob<DailyBackupJob>(opts => opts.WithIdentity(jobKey));
            q.AddTrigger(opts => opts
                .ForJob(jobKey)
                .WithIdentity($"{nameof(DailyBackupJob)}-trigger")
                .WithCronSchedule(DailyBackupJob.EveryHalfHour));
        });
    }
}
