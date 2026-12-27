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
    /// <summary>Kept on the database itself, so it goes away with the data it speaks of.</summary>
    private const string LastGoodCopyProperty = "Gym360.LastGoodCopyUtc";

    private const int TimeoutSeconds = 30 * 60;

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

    public async Task<DateTime?> LastGoodCopyUtcAsync(CancellationToken cancellationToken)
    {
        await using var connection = await OpenAsync(cancellationToken);
        await using var command = Command(connection, LastCopy, ("@name", LastGoodCopyProperty));

        return await command.ExecuteScalarAsync(cancellationToken) is string value
            ? DateTime.Parse(value, CultureInfo.InvariantCulture, DateTimeStyles.RoundtripKind)
            : null;
    }

    public async Task TakeAsync(string fileName, DateTime startedAtUtc, CancellationToken cancellationToken)
    {
        await using var connection = await OpenAsync(cancellationToken);
        var file = ("@file", $"{_folder}/{fileName}");

        await RunAsync(connection, "EXEC master.dbo.xp_create_subdir @folder;", cancellationToken, ("@folder", _folder));
        await RunAsync(connection, WriteCopy, cancellationToken, ("@database", connection.Database), file);
        await RunAsync(connection, ReadCopyBack, cancellationToken, file);
        await RunAsync(connection, RememberCopy, cancellationToken,
            ("@name", LastGoodCopyProperty),
            ("@value", startedAtUtc.ToString("O", CultureInfo.InvariantCulture)));
    }

    private async Task<SqlConnection> OpenAsync(CancellationToken cancellationToken)
    {
        var connection = new SqlConnection(_connectionString);
        await connection.OpenAsync(cancellationToken);
        return connection;
    }

    private static async Task RunAsync(
        SqlConnection connection, string sql, CancellationToken cancellationToken, params (string Name, string Value)[] values)
    {
        await using var command = Command(connection, sql, values);
        await command.ExecuteNonQueryAsync(cancellationToken);
    }

    private static SqlCommand Command(SqlConnection connection, string sql, params (string Name, string Value)[] values)
    {
        var command = new SqlCommand(sql, connection) { CommandTimeout = TimeoutSeconds };
        foreach (var (name, value) in values)
            command.Parameters.AddWithValue(name, value);
        return command;
    }
}
