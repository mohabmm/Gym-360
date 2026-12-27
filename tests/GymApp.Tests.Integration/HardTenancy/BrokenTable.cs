namespace GymApp.Tests.Integration.HardTenancy;

/// <summary>Takes one of a gym's tables away (as a half-finished upgrade would) and puts it back on dispose.</summary>
internal sealed class BrokenTable : IAsyncDisposable
{
    private readonly Func<string, Task> _execute;
    private readonly string _schema;
    private readonly string _table;

    private BrokenTable(Func<string, Task> execute, string schema, string table) =>
        (_execute, _schema, _table) = (execute, schema, table);

    public static async Task<BrokenTable> TakeAsync(Func<string, Task> execute, string schema, string table)
    {
        await execute($"EXEC sp_rename '{schema}.{table}', '{table}_gone'");
        return new BrokenTable(execute, schema, table);
    }

    public async ValueTask DisposeAsync() => await _execute($"EXEC sp_rename '{_schema}.{_table}_gone', '{_table}'");
}
