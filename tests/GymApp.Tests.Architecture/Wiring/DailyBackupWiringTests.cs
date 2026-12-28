using FluentAssertions;
using GymApp.Common.Application.Abstractions;
using GymApp.Common.Application.Backup;
using GymApp.Common.Infrastructure.Backup;
using Microsoft.Extensions.Logging;
using NSubstitute;
using NSubstitute.ExceptionExtensions;
using Quartz;

namespace GymApp.Tests.Architecture.Wiring;

public sealed class DailyBackupWiringTests
{
    [Fact]
    public async Task A_copy_that_fails_is_logged_as_an_error_and_the_schedule_goes_on()
    {
        var backup = Substitute.For<IDatabaseBackup>();
        backup.TakeAsync(default!, default).ThrowsAsyncForAnyArgs(new InvalidOperationException("disk is full"));
        var logger = Substitute.For<ILogger<DailyBackupJob>>();
        var job = new DailyBackupJob(new DailyBackupRunner(backup, Substitute.For<IDateTimeProvider>()), logger);

        await job.Execute(Substitute.For<IJobExecutionContext>());

        logger.ReceivedCalls().Single(call => call.GetMethodInfo().Name == nameof(ILogger.Log))
            .GetArguments()[0].Should().Be(LogLevel.Error);
    }

    // Anywhere else the copies would be inside the container, and the next deploy would throw them away.
    [Fact]
    public void The_deployed_server_takes_the_copies_and_keeps_them_on_the_database_volume()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root.FullName, "docker-compose.yml")))
            root = root.Parent!;
        var compose = File.ReadAllText(Path.Combine(root.FullName, "docker-compose.yml"));
        var settings = File.ReadAllText(Path.Combine(root.FullName, "src/API/GymApp.Api/appsettings.json"));

        compose.Should().Contain("Backup__Enabled=${BACKUP_ENABLED:-true}").And.Contain("- gymapp-db-data:/var/opt/mssql\n");
        settings.Should().Contain("\"Folder\": \"/var/opt/mssql/backup\"");
    }
}
