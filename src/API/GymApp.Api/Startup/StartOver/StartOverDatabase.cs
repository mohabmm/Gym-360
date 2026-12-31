using System.Text.Json;
using GymApp.Common.Infrastructure.Tenancy.Provisioning;
using Microsoft.Data.SqlClient;

namespace GymApp.Api.Startup.StartOver;

/// <summary>What was deleted or changed, table by table over all gyms, and the files that belonged to those rows.</summary>
internal sealed record StartOverResult(IReadOnlyDictionary<string, int> Rows, IReadOnlyList<string> Photos, IReadOnlyList<string> Recordings);

/// <summary>
/// The database side of a start over: all of it in one transaction, so it happens completely or not at all.
/// </summary>
internal sealed class StartOverDatabase(string connectionString)
{
    private const int TimeoutSeconds = 300;

    private const string AlreadyDone = "SELECT COUNT(*) FROM [identity].platform_settings WHERE [Key] = @key;";

    // Never an account that runs a gym or the platform, whatever its email.
    private const string Candidates = """
        SELECT u.Id, u.email, u.role FROM [identity].users u
        WHERE u.created_at < @before AND u.role IN (@member, @coach) AND u.owner_id IS NULL
          AND NOT EXISTS (SELECT 1 FROM [identity].platform_admins a WHERE a.user_id = u.Id)
          AND NOT EXISTS (SELECT 1 FROM [identity].owners o WHERE o.UserId = u.Id)
          AND NOT EXISTS (SELECT 1 FROM gyms_registry.gyms g WHERE g.OwnerId = u.Id);
        """;

    // Closed gyms too: their tables are still there. A gym that never got its tables has nothing to delete.
    private const string EveryGym =
        "SELECT SchemaPrefix FROM gyms_registry.gyms WHERE SCHEMA_ID(SchemaPrefix + '_gyms') IS NOT NULL;";

    private const string MakeLists = """
        CREATE TABLE #people (Id uniqueidentifier PRIMARY KEY);
        CREATE TABLE #packages (Id uniqueidentifier PRIMARY KEY);
        CREATE TABLE #sessions (Id uniqueidentifier PRIMARY KEY);
        CREATE TABLE #mentions (Id nvarchar(36) COLLATE DATABASE_DEFAULT PRIMARY KEY);
        """;

    private const string MentionPeople = "TRUNCATE TABLE #mentions; INSERT #mentions SELECT CONVERT(nvarchar(36), Id) FROM #people;";

    private const string PhotoFiles =
        "SELECT StorageKey FROM [{g}_progress].progress_photos WHERE StorageKey IS NOT NULL AND UserId IN (SELECT Id FROM #people);";

    private const string RecordingFiles =
        "SELECT StorageKey FROM [{g}_scheduling].session_voice_notes WHERE StorageKey IS NOT NULL AND SessionId IN (SELECT Id FROM #sessions);";

    private const string Remember =
        "INSERT [identity].platform_settings (Id, [Key], [Value], UpdatedAt) VALUES (NEWID(), @key, @value, SYSUTCDATETIME());";

    public async Task<bool> IsDoneAsync(StartOverRequest request, CancellationToken cancellationToken)
    {
        await using var connection = await OpenAsync(cancellationToken);
        await using var command = new Statement(AlreadyDone, ("@key", request.Key)).On(connection);
        return (int)(await command.ExecuteScalarAsync(cancellationToken))! > 0;
    }

    public async Task<List<StoredAccount>> CandidatesAsync(StartOverRequest request, CancellationToken cancellationToken)
    {
        await using var connection = await OpenAsync(cancellationToken);
        await using var command = new Statement(Candidates,
            ("@before", request.AskedAtUtc), ("@member", request.Member.Role), ("@coach", request.Coach.Role)).On(connection);
        return await ReadAsync(command, row => new StoredAccount(row.GetGuid(0), row.GetString(1), row.GetString(2)), cancellationToken);
    }

    public async Task<StartOverResult> EraseAsync(StartOverRequest request, IReadOnlyList<Guid> people, CancellationToken cancellationToken)
    {
        await using var connection = await OpenAsync(cancellationToken);
        await using var transaction = (SqlTransaction)await connection.BeginTransactionAsync(cancellationToken);
        var work = new Work(connection, transaction, cancellationToken);

        await work.RunAsync(new(MakeLists));
        foreach (var person in people)
            await work.RunAsync(new("INSERT #people VALUES (@id);", ("@id", person)));

        foreach (var prefix in await work.TextsAsync(new(EveryGym)))
            await work.EraseFromGymAsync(new Tables(prefix));
        await work.EraseAccountsAsync(people.Count);

        await work.RunAsync(new(Remember, ("@key", request.Key), ("@value", JsonSerializer.Serialize(work.Rows))));
        await transaction.CommitAsync(cancellationToken);
        return new StartOverResult(work.Rows, work.Photos, work.Recordings);
    }

    private sealed record Statement(string Sql, params (string Name, object Value)[] Values)
    {
        public SqlCommand On(SqlConnection connection, SqlTransaction? transaction = null)
        {
            var command = new SqlCommand(Sql, connection, transaction) { CommandTimeout = TimeoutSeconds };
            foreach (var (name, value) in Values)
                command.Parameters.AddWithValue(name, value);
            return command;
        }
    }

    /// <summary>One gym's own tables, or with no gym the ones all gyms share.</summary>
    private sealed record Tables(string? Gym)
    {
        public Statement In(string sql) => new(sql.Replace("{g}", Gym, StringComparison.Ordinal));

        public Statement For(StartOverStep step)
        {
            var table = $"[{(Gym is null ? step.Module : $"{Gym}_{step.Module}")}].{step.Table}";
            var action = step.Set is null ? $"DELETE FROM {table}" : $"UPDATE {table} SET {step.Set}";
            return In($"{action} WHERE {step.Where};");
        }
    }

    /// <summary>One transaction's statements and what they did so far.</summary>
    private sealed class Work(SqlConnection connection, SqlTransaction transaction, CancellationToken cancellationToken)
    {
        public SortedDictionary<string, int> Rows { get; } = new(StringComparer.Ordinal);
        public List<string> Photos { get; } = [];
        public List<string> Recordings { get; } = [];

        public async Task EraseFromGymAsync(Tables tables)
        {
            SchemaCreator.ValidatePrefix(tables.Gym!);
            await RunAsync(new("TRUNCATE TABLE #packages; TRUNCATE TABLE #sessions;"));
            await RunAsync(tables.In(StartOverSteps.FillPackages + StartOverSteps.FillSessions));
            await RunAsync(tables.In(StartOverSteps.FillMentions));
            Photos.AddRange(await TextsAsync(tables.In(PhotoFiles)));
            Recordings.AddRange(await TextsAsync(tables.In(RecordingFiles)));

            foreach (var step in StartOverSteps.OfAGym)
                await CarryOutAsync(step, tables);
        }

        public async Task EraseAccountsAsync(int expected)
        {
            await RunAsync(new(MentionPeople));
            foreach (var step in StartOverSteps.OfTheAccounts)
                await CarryOutAsync(step, new Tables(Gym: null));

            if (Rows.GetValueOrDefault("identity.users") != expected)
                throw new InvalidOperationException("Start over: not exactly the accounts that were asked for. Nothing is deleted.");
        }

        public async Task<int> RunAsync(Statement statement)
        {
            await using var command = statement.On(connection, transaction);
            return await command.ExecuteNonQueryAsync(cancellationToken);
        }

        public async Task<List<string>> TextsAsync(Statement statement)
        {
            await using var command = statement.On(connection, transaction);
            return await ReadAsync(command, row => row.GetString(0), cancellationToken);
        }

        private async Task CarryOutAsync(StartOverStep step, Tables tables)
        {
            var rows = await RunAsync(tables.For(step));
            if (rows > 0)
                Rows[$"{step.Module}.{step.Table}"] = Rows.GetValueOrDefault($"{step.Module}.{step.Table}") + rows;
        }
    }

    private async Task<SqlConnection> OpenAsync(CancellationToken cancellationToken)
    {
        var connection = new SqlConnection(connectionString);
        await connection.OpenAsync(cancellationToken);
        return connection;
    }

    private static async Task<List<T>> ReadAsync<T>(SqlCommand command, Func<SqlDataReader, T> read, CancellationToken cancellationToken)
    {
        await using var reader = await command.ExecuteReaderAsync(cancellationToken);
        var rows = new List<T>();
        while (await reader.ReadAsync(cancellationToken))
            rows.Add(read(reader));
        return rows;
    }
}
