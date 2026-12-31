using System.Globalization;
using GymApp.Common.Application.Backup;
using Microsoft.Data.SqlClient;
using Microsoft.Extensions.Configuration;

namespace GymApp.Common.Infrastructure.Backup;

/// <summary>
/// SQL Server writes the copy itself, into a folder of its own data volume (docker-compose
/// `gymapp-db-data`): the file survives a new deploy, and no web app can reach that volume.
/// BACKUP and RESTORE have no EF equivalent, so this is the one place that talks to the server directly.
/// </summary>
public sealed class SqlServerDatabaseBackup : IDatabaseBackup
{
    /// <summary>"time|slot", kept on the database itself, so it goes away with the data it speaks of.</summary>
    private const string LastGoodCopyProperty = "Gym360.LastGoodCopy";

    private const int CopyTimeoutSeconds = 30 * 60;
    private const int QuestionTimeoutSeconds = 10;

    // COPY_ONLY: an ordinary full backup starts a log chain, and with no log backups the
    // transaction log would then grow until the disk is full.
    private const string WriteCopy =
        "BACKUP DATABASE @database TO DISK = @file WITH COPY_ONLY, FORMAT, INIT, CHECKSUM;";

    private const string ReadCopyBack = "RESTORE VERIFYONLY FROM DISK = @file WITH CHECKSUM;";

    private const string RememberCopy = """
        IF EXISTS (SELECT 1 FROM sys.extended_properties WHERE class = 0 AND name = @name)
            EXEC sys.sp_updateextendedproperty @name = @name, @value = @value;
        ELSE
            EXEC sys.sp_addextendedproperty @name = @name, @value = @value;
        """;

    // A new value after every restore, and for a database made from nothing. Each of those starts a
    // folder of its own, so the copies from before the trouble are never written over.
    private const string Lineage =
        "SELECT LEFT(CONVERT(nvarchar(36), recovery_fork_guid), 8) FROM sys.database_recovery_status WHERE database_id = DB_ID();";

    private const string LastCopy =
        "SELECT CAST(value AS nvarchar(40)) FROM sys.extended_properties WHERE class = 0 AND name = @name;";

    private readonly string _connectionString;
    private readonly string _folder;

    public SqlServerDatabaseBackup(IConfiguration configuration)
    {
        _connectionString = configuration.GetConnectionString("Database")
            ?? throw new InvalidOperationException("ConnectionStrings:Database is not configured.");
        _folder = (configuration["Backup:Folder"] ?? "/var/opt/mssql/backup").TrimEnd('/');
    }

    public async Task<GoodCopy?> LastGoodCopyAsync(CancellationToken cancellationToken)
    {
        await using var connection = await OpenAsync(cancellationToken);
        var value = await AskAsync(connection, LastCopy, cancellationToken, ("@name", LastGoodCopyProperty));
        if (value is null)
            return null;

        var parts = value.Split('|');
        return new GoodCopy(
            DateTime.Parse(parts[0], CultureInfo.InvariantCulture, DateTimeStyles.RoundtripKind),
            int.Parse(parts[1], CultureInfo.InvariantCulture));
    }

    public async Task TakeAsync(GoodCopy copy, CancellationToken cancellationToken)
    {
        await using var connection = await OpenAsync(cancellationToken);
        await WriteAndReadBackAsync(connection, $"copy-{copy.Slot}.bak", cancellationToken);
        await RunAsync(connection, RememberCopy, cancellationToken,
            ("@name", LastGoodCopyProperty),
            ("@value", string.Create(CultureInfo.InvariantCulture, $"{copy.TakenAtUtc:O}|{copy.Slot}")));
    }

    public async Task KeepAsync(string name, CancellationToken cancellationToken)
    {
        await using var connection = await OpenAsync(cancellationToken);
        await WriteAndReadBackAsync(connection, $"kept-{name}.bak", cancellationToken);
    }

    private async Task WriteAndReadBackAsync(SqlConnection connection, string fileName, CancellationToken cancellationToken)
    {
        var folder = $"{_folder}/{await AskAsync(connection, Lineage, cancellationToken)}";
        var file = ("@file", $"{folder}/{fileName}");

        await RunAsync(connection, "EXEC master.dbo.xp_create_subdir @folder;", cancellationToken, ("@folder", folder));
        await RunAsync(connection, WriteCopy, cancellationToken, ("@database", connection.Database), file);
        await RunAsync(connection, ReadCopyBack, cancellationToken, file);
    }

    private async Task<SqlConnection> OpenAsync(CancellationToken cancellationToken)
    {
        var connection = new SqlConnection(_connectionString);
        await connection.OpenAsync(cancellationToken);
        return connection;
    }

    private static async Task<string?> AskAsync(
        SqlConnection connection, string sql, CancellationToken cancellationToken, params (string Name, string Value)[] values)
    {
        await using var command = Command(connection, sql, values);
        command.CommandTimeout = QuestionTimeoutSeconds;
        return await command.ExecuteScalarAsync(cancellationToken) as string;
    }

    private static async Task RunAsync(
        SqlConnection connection, string sql, CancellationToken cancellationToken, params (string Name, string Value)[] values)
    {
        await using var command = Command(connection, sql, values);
        command.CommandTimeout = CopyTimeoutSeconds;
        await command.ExecuteNonQueryAsync(cancellationToken);
    }

    private static SqlCommand Command(SqlConnection connection, string sql, (string Name, string Value)[] values)
    {
        var command = new SqlCommand(sql, connection);
        foreach (var (name, value) in values)
            command.Parameters.AddWithValue(name, value);
        return command;
    }
}
