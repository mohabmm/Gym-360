using System.Data;
using Microsoft.Data.SqlClient;

namespace GymApp.Tests.Integration.HardTenancy;

/// <summary>
/// Every column in a gym's tables that can name a person, found in the database itself, so a table
/// added tomorrow is asked about too. Each gets a row that names the person and nothing else real.
/// </summary>
internal sealed class PersonRows(string connectionString)
{
    private static readonly string[] PersonColumns =
        ["MemberId", "UserId", "TraineeId", "ClientId", "TrainerId", "StaffId", "SenderId", "OwnerTrainerId"];

    // The phone's own number for a workout it sent, not a person.
    private const string NotAPerson = "plan_workout_completions.ClientId";

    public sealed record Place(string Schema, string Table, string Column)
    {
        public string Name => $"{Table}.{Column}";
    }

    private sealed record Column(string Name, string Type, int Length, bool Skip);

    public async Task<List<Place>> FindAsync(params string[] schemas)
    {
        var places = await ReadAsync(
            "SELECT s.name, t.name, c.name FROM sys.columns c JOIN sys.tables t ON t.object_id = c.object_id JOIN sys.schemas s ON s.schema_id = t.schema_id",
            row => new Place(row.GetString(0), row.GetString(1), row.GetString(2)));
        return places
            .Where(p => schemas.Contains(p.Schema) && PersonColumns.Contains(p.Column) && p.Name != NotAPerson)
            .ToList();
    }

    public async Task PutAsync(Place place, Guid person)
    {
        var table = $"[{place.Schema}].[{place.Table}]";
        var columns = await ReadAsync(
            $"SELECT c.name, ty.name, CAST(c.max_length AS int), CAST(CASE WHEN c.is_nullable = 1 OR c.is_identity = 1 OR ty.name = 'timestamp' THEN 1 ELSE 0 END AS bit) "
            + $"FROM sys.columns c JOIN sys.types ty ON ty.user_type_id = c.user_type_id WHERE c.object_id = OBJECT_ID('{table}')",
            row => new Column(row.GetString(0), row.GetString(1), row.GetInt32(2), row.GetBoolean(3)));
        var filled = columns.Where(c => !c.Skip && c.Name != place.Column).ToList();
        var names = string.Join(", ", filled.Select(c => $"[{c.Name}]").Append($"[{place.Column}]"));
        var values = string.Join(", ", filled.Select(Filler).Append($"'{person}'"));

        // The row's parents (a class, a workout) are not needed: only whose row it is matters here.
        await RunAsync($"ALTER TABLE {table} NOCHECK CONSTRAINT ALL; INSERT INTO {table} ({names}) VALUES ({values})");
    }

    public async Task<List<string>> NamingAsync(IEnumerable<Place> places, Guid person)
    {
        var naming = new List<string>();
        foreach (var place in places)
        {
            var rows = await ReadAsync(
                $"SELECT 1 FROM [{place.Schema}].[{place.Table}] WHERE [{place.Column}] = '{person}'", row => row.GetInt32(0));
            naming.AddRange(rows.Select(_ => place.Name));
        }

        return naming;
    }

    private static string Filler(Column column) => column.Type switch
    {
        "uniqueidentifier" => "NEWID()",
        "nvarchar" or "varchar" or "nchar" => column.Length is > 0 and < 16 ? "'x'" : "LEFT(NEWID(), 8)",
        "date" or "datetime2" or "datetime" or "datetimeoffset" => "SYSUTCDATETIME()",
        "time" => "'10:00'",
        "varbinary" => "0x",
        _ => "1",
    };

    private async Task RunAsync(string sql)
    {
        await using var connection = new SqlConnection(connectionString);
        await connection.OpenAsync();
        await using var command = new SqlCommand(sql, connection);
        await command.ExecuteNonQueryAsync();
    }

    private async Task<List<T>> ReadAsync<T>(string sql, Func<IDataRecord, T> read)
    {
        await using var connection = new SqlConnection(connectionString);
        await connection.OpenAsync();
        await using var command = new SqlCommand(sql, connection);
        await using var reader = await command.ExecuteReaderAsync();
        var rows = new List<T>();
        while (await reader.ReadAsync())
            rows.Add(read(reader));
        return rows;
    }
}
