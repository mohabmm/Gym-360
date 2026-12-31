using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Common.Application.Abstractions;
using GymApp.Common.Application.Backup;
using GymApp.Common.Infrastructure.Backup;
using GymApp.Tests.Integration.Abstractions;
using Microsoft.AspNetCore.Hosting;
using Microsoft.Data.SqlClient;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Diagnostics.HealthChecks;
using Microsoft.Extensions.Options;
using Quartz;

namespace GymApp.Tests.Integration.Backup;

/// <summary>The daily copy on a real SQL Server: it is only worth something if it can be restored.</summary>
public sealed class DailyBackupIntegrationTests(IntegrationTestWebAppFactory factory) : BaseIntegrationTest(factory)
{
    private const string Folder = "/var/opt/mssql/backup";
    private static readonly DateTime Started = new(2027, 1, 9, 1, 30, 0, DateTimeKind.Utc);

    private static GoodCopy Copy(int slot) => new(Started.AddDays(slot), slot);

    private Task<object?> FolderOfAsync(string gym) =>
        AskAsync(gym, $"SELECT '{Folder}/' + LEFT(CONVERT(nvarchar(36), recovery_fork_guid), 8) FROM sys.database_recovery_status WHERE database_id = DB_ID()");

    private string AppDatabase => GetService<IConfiguration>().GetConnectionString("Database")!;

    private string ConnectionTo(string database) =>
        new SqlConnectionStringBuilder(AppDatabase) { InitialCatalog = database, Pooling = false }.ConnectionString;

    private static SqlServerDatabaseBackup BackupOf(string connectionString) =>
        new(new ConfigurationBuilder().AddInMemoryCollection(new Dictionary<string, string?>
        {
            ["ConnectionStrings:Database"] = connectionString,
            ["Backup:Folder"] = Folder,
        }).Build());

    private static async Task<object?> AskAsync(string connectionString, string sql)
    {
        await using var connection = new SqlConnection(connectionString);
        await connection.OpenAsync();
        await using var command = new SqlCommand(sql, connection) { CommandTimeout = 300 };
        return await command.ExecuteScalarAsync();
    }

    /// <summary>A small gym of its own: other tests keep writing to the shared database.</summary>
    private async Task<string> NewGymDatabaseAsync(string name)
    {
        await AskAsync(ConnectionTo("master"), $"CREATE DATABASE [{name}]");
        await AskAsync(ConnectionTo(name), """
            CREATE TABLE sessions (id int PRIMARY KEY, client nvarchar(50), note nvarchar(200));
            INSERT sessions VALUES (1, N'أحمد', N'بنش 3×10'), (2, N'منى', N'سكوات'), (3, N'Sara', N'Lat pull-down');
            """);
        return ConnectionTo(name);
    }

    private async Task<string> RestoreAsync(string file, string from, string to)
    {
        await AskAsync(ConnectionTo("master"), RestoredCopy.Sql(file, from, to));
        return ConnectionTo(to);
    }

    private const string Everything = "SELECT STRING_AGG(CONCAT(id, client, note), '|') WITHIN GROUP (ORDER BY id) FROM sessions";
    private const string AllThree = "1أحمدبنش 3×10|2منىسكوات|3SaraLat pull-down";

    [Fact]
    public async Task What_was_lost_after_the_copy_comes_back_from_it()
    {
        var gym = await NewGymDatabaseAsync("backup_lost");
        await BackupOf(gym).TakeAsync(Copy(1), default);
        await AskAsync(gym, "DELETE sessions");

        var restored = await RestoreAsync($"{await FolderOfAsync(gym)}/copy-1.bak", "backup_lost", "backup_lost_restored");

        (await AskAsync(restored, Everything)).Should().Be(AllThree);
        (await AskAsync(gym, Everything)).Should().Be(DBNull.Value, "the restore must not touch the original");
    }

    [Fact]
    public async Task The_last_good_copy_is_remembered_with_its_file()
    {
        var backup = BackupOf(await NewGymDatabaseAsync("backup_time"));
        (await backup.LastGoodCopyAsync(default)).Should().BeNull();

        await backup.TakeAsync(Copy(1), default);
        await backup.TakeAsync(Copy(2), default);

        var last = await backup.LastGoodCopyAsync(default);
        last.Should().Be(Copy(2));
        last!.TakenAtUtc.Kind.Should().Be(DateTimeKind.Utc);
    }

    [Fact]
    public async Task A_kept_copy_restores_and_leaves_the_daily_ones_and_their_turn_alone()
    {
        var gym = await NewGymDatabaseAsync("backup_kept");
        var backup = BackupOf(gym);
        await backup.TakeAsync(Copy(1), default);

        await backup.KeepAsync("before-the-change", default);

        (await backup.LastGoodCopyAsync(default)).Should().Be(Copy(1));
        var restored = await RestoreAsync($"{await FolderOfAsync(gym)}/kept-before-the-change.bak", "backup_kept", "backup_kept_restored");
        (await AskAsync(restored, Everything)).Should().Be(AllThree);
    }

    [Fact]
    public async Task A_copy_that_fails_is_reported_never_counts_and_leaves_the_one_before_it_whole()
    {
        var gym = await NewGymDatabaseAsync("backup_failed");
        var backup = BackupOf(gym);
        await backup.TakeAsync(Copy(1), default);
        var folder = await FolderOfAsync(gym);
        await AskAsync(ConnectionTo("master"), $"EXEC xp_create_subdir N'{folder}/copy-2.bak'"); // cannot be written as a file

        await backup.Invoking(b => b.TakeAsync(Copy(2), default)).Should().ThrowAsync<SqlException>();

        (await backup.LastGoodCopyAsync(default)).Should().Be(Copy(1));
        (await AskAsync(await RestoreAsync($"{folder}/copy-1.bak", "backup_failed", "backup_failed_restored"), Everything)).Should().Be(AllThree);
    }

    // The restored data believes its last copy is a day older than it is, so a new one is taken at once.
    [Fact]
    public async Task After_a_restore_the_copies_go_to_a_new_folder_and_the_old_ones_stay()
    {
        var gym = await NewGymDatabaseAsync("backup_again");
        await BackupOf(gym).TakeAsync(Copy(1), default);
        await BackupOf(gym).TakeAsync(Copy(2), default);
        var folder = await FolderOfAsync(gym);
        var restored = await RestoreAsync($"{folder}/copy-2.bak", "backup_again", "backup_again_restored");
        await AskAsync(restored, "DELETE sessions");

        var next = DailyBackup.NextSlot(await BackupOf(restored).LastGoodCopyAsync(default));
        next.Should().Be(2, "that is the very file it came from");
        await BackupOf(restored).TakeAsync(Copy(next), default);

        (await FolderOfAsync(restored)).Should().NotBe(folder);
        (await AskAsync(await RestoreAsync($"{folder}/copy-2.bak", "backup_again", "backup_again_twice"), Everything)).Should().Be(AllThree);
    }

    [Fact]
    public async Task The_copy_does_not_make_the_transaction_log_grow_for_ever()
    {
        var gym = await NewGymDatabaseAsync("backup_log");

        await BackupOf(gym).TakeAsync(Copy(1), default);

        (await AskAsync(gym, "SELECT last_log_backup_lsn FROM sys.database_recovery_status WHERE database_id = DB_ID()"))
            .Should().Be(DBNull.Value, "a log chain without log backups keeps every change on the disk");
    }

    private sealed class Clock(DateTime now) : IDateTimeProvider
    {
        public DateTime UtcNow => now;
    }

    private static async Task<(HttpStatusCode Status, string Word)> OutsideWatcherAsync(HttpClient client)
    {
        var response = await client.GetAsync("/health/backup");
        return (response.StatusCode, await response.Content.ReadAsStringAsync());
    }

    [Fact]
    public async Task A_server_with_the_copies_switched_off_says_so_to_the_watcher_and_is_not_restarted_for_it()
    {
        (await OutsideWatcherAsync(HttpClient)).Should().Be((HttpStatusCode.ServiceUnavailable, "off"));

        // /health/live runs every registered check, and a failing one gets the container restarted.
        GetService<IOptions<HealthCheckServiceOptions>>().Value.Registrations
            .Should().NotContain(check => check.Name.Contains("backup", StringComparison.OrdinalIgnoreCase));
    }

    [Fact]
    public async Task Switched_on_the_scheduled_job_takes_the_copy_and_the_status_turns_from_late_to_ok()
    {
        var gym = await NewGymDatabaseAsync("backup_status");
        await using var server = Factory.WithWebHostBuilder(host =>
        {
            host.UseSetting("Backup:Enabled", "true");
            host.ConfigureServices(services =>
            {
                services.AddSingleton<IDatabaseBackup>(BackupOf(gym));
                services.AddSingleton(sp => new DailyBackupRunner(sp.GetRequiredService<IDatabaseBackup>(), new Clock(Started.AddHours(5))));
            });
        });
        var client = server.CreateClient();
        (await OutsideWatcherAsync(client)).Should().Be((HttpStatusCode.ServiceUnavailable, "late"));
        var scheduler = await server.Services.GetRequiredService<ISchedulerFactory>().GetScheduler();
        var trigger = (await scheduler.GetTriggersOfJob(new JobKey(nameof(DailyBackupJob)))).Single();
        var first = trigger.GetFireTimeAfter(Started.AddSeconds(-1));
        first.Should().Be(new DateTimeOffset(Started), "03:30 in Cairo is one of its times");
        trigger.GetFireTimeAfter(first).Should().Be(new DateTimeOffset(Started.AddMinutes(30)), "a failed copy is tried again soon");

        await BackgroundJob.RunAsync(server.Services, nameof(DailyBackupJob));

        (await OutsideWatcherAsync(client)).Should().Be((HttpStatusCode.OK, "ok"));
        (await AskAsync(gym, "SELECT COUNT(*) FROM msdb.dbo.backupset WHERE database_name = 'backup_status'")).Should().Be(1);
    }

    [Fact]
    public async Task Only_a_platform_admin_sees_when_the_last_copy_was_taken()
    {
        const string url = "api/v1/admin/backup-status";
        (await HttpClient.GetAsync(url)).StatusCode.Should().Be(HttpStatusCode.Unauthorized);
        (await CreateGymOwnerClient().GetAsync(url)).StatusCode.Should().Be(HttpStatusCode.Forbidden);

        var answer = await CreateAdminClient().GetFromJsonAsync<JsonElement>(url);

        answer.GetProperty("data").GetProperty("state").GetString().Should().Be("off");
        answer.GetProperty("data").TryGetProperty("lastGoodCopyAt", out _).Should().BeTrue();
    }
}
