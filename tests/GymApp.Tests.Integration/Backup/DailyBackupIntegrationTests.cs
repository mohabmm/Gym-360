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

namespace GymApp.Tests.Integration.Backup;

/// <summary>The daily copy on a real SQL Server: it is only worth something if it can be restored.</summary>
public sealed class DailyBackupIntegrationTests(IntegrationTestWebAppFactory factory) : BaseIntegrationTest(factory)
{
    private const string Folder = "/var/opt/mssql/backup";
    private static readonly DateTime Started = new(2027, 1, 9, 1, 30, 0, DateTimeKind.Utc);

    private string AppDatabase => GetService<IConfiguration>().GetConnectionString("Database")!;

    private string ConnectionTo(string database) =>
        new SqlConnectionStringBuilder(AppDatabase) { InitialCatalog = database, Pooling = false }.ConnectionString;

    private static SqlServerDatabaseBackup BackupOf(string connectionString, string folder = Folder) =>
        new(new ConfigurationBuilder().AddInMemoryCollection(new Dictionary<string, string?>
        {
            ["ConnectionStrings:Database"] = connectionString,
            ["Backup:Folder"] = folder,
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
        await AskAsync(ConnectionTo("master"), RestoredCopy.Sql($"{Folder}/{file}", from, to));
        return ConnectionTo(to);
    }

    [Fact]
    public async Task What_was_lost_after_the_copy_comes_back_from_it()
    {
        var gym = await NewGymDatabaseAsync("backup_lost");
        await BackupOf(gym).TakeAsync("lost.bak", Started, default);
        await AskAsync(gym, "DELETE sessions");

        var restored = await RestoreAsync("lost.bak", "backup_lost", "backup_lost_restored");

        const string everything = "SELECT STRING_AGG(CONCAT(id, client, note), '|') WITHIN GROUP (ORDER BY id) FROM sessions";
        (await AskAsync(restored, everything)).Should().Be("1أحمدبنش 3×10|2منىسكوات|3SaraLat pull-down");
        (await AskAsync(gym, everything)).Should().Be(DBNull.Value, "the restore must not touch the original");
    }

    [Fact]
    public async Task The_time_of_a_good_copy_is_remembered_and_the_next_one_replaces_it()
    {
        var backup = BackupOf(await NewGymDatabaseAsync("backup_time"));
        (await backup.LastGoodCopyUtcAsync(default)).Should().BeNull();

        await backup.TakeAsync("time.bak", Started, default);
        await backup.TakeAsync("time.bak", Started.AddDays(1), default);

        var last = await backup.LastGoodCopyUtcAsync(default);
        last.Should().Be(Started.AddDays(1));
        last!.Value.Kind.Should().Be(DateTimeKind.Utc);
    }

    [Fact]
    public async Task A_copy_that_could_not_be_written_is_reported_and_never_counts()
    {
        var backup = BackupOf(await NewGymDatabaseAsync("backup_failed"), folder: "/proc/no-such-place");

        await backup.Invoking(b => b.TakeAsync("failed.bak", Started, default)).Should().ThrowAsync<SqlException>();

        (await backup.LastGoodCopyUtcAsync(default)).Should().BeNull();
    }

    [Fact]
    public async Task The_copy_does_not_make_the_transaction_log_grow_for_ever()
    {
        var gym = await NewGymDatabaseAsync("backup_log");

        await BackupOf(gym).TakeAsync("log.bak", Started, default);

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
