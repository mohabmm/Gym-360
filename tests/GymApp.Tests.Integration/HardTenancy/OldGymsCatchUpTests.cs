using GymApp.Common.Application.Tenancy;
using GymApp.Common.Infrastructure.Tenancy.Provisioning;
using GymApp.Modules.Billing.Infrastructure.Data;
using GymApp.Modules.Gyms.Infrastructure.Data;
using GymApp.Modules.Progress.Infrastructure.Persistence;
using GymApp.Modules.Scheduling.Infrastructure.Persistence;
using GymApp.Modules.Training.Infrastructure.Data;
using Microsoft.Data.SqlClient;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore.Migrations;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.HardTenancy;

/// <summary>
/// A gym's tables are made once, when it opens. Everything added to the product since then reaches it
/// only through the patches a deploy runs, so a forgotten one breaks the older gyms and nobody else.
/// </summary>
public sealed class OldGymsCatchUpTests : HardTenancyTest
{
    /// <summary>The last migration of each module before gyms had to be patched.</summary>
    private const string FirstPatchedMonth = "202611";

    public OldGymsCatchUpTests(HardTenancyWebAppFactory factory) : base(factory) { }

    [Fact]
    public async Task A_gym_opened_before_the_patches_ends_with_the_same_tables_as_one_opened_today()
    {
        var old = await OpenGymAsync("Opened long ago");
        await RemakeWithOldTablesAsync(old);
        (await TablesOfAsync(old)).Should().NotContain("billing.session_packages.IsTrial bit NULL=NO", "the test starts from the old tables");

        await using (var deployed = Factory.WithWebHostBuilder(_ => { }))
            await HardTenancyWebAppFactory.PauseSchedulerAsync(deployed.Services);

        var (caughtUp, today) = (await TablesOfAsync(old), await TablesOfAsync(await OpenGymAsync("Opened today")));
        string.Join('\n', today.Except(caughtUp)).Should().BeEmpty("a gym already open needs a schema patch for every change");
        string.Join('\n', caughtUp.Except(today)).Should().BeEmpty("a patch must not add what a new gym does not get");
    }

    private async Task RemakeWithOldTablesAsync(GymRegistration gym)
    {
        using var scope = Factory.ScopeFor(gym);
        DbContext[] modulesChangedSince =
        [
            scope.ServiceProvider.GetRequiredService<GymsDbContext>(),
            scope.ServiceProvider.GetRequiredService<TrainingDbContext>(),
            scope.ServiceProvider.GetRequiredService<ProgressDbContext>(),
            scope.ServiceProvider.GetRequiredService<SchedulingDbContext>(),
            scope.ServiceProvider.GetRequiredService<BillingDbContext>(),
        ];
        foreach (var module in modulesChangedSince)
        {
            await SqlAsync(DropTables(module.Model.GetDefaultSchema()!));
            foreach (var step in OldTables(module).Select(sql => InGym(sql, gym)))
                await SqlAsync(step);
        }
    }

    private static string DropTables(string schema) => $@"
        DECLARE @sql nvarchar(max) = N'';
        SELECT @sql += N'ALTER TABLE [{schema}].' + QUOTENAME(OBJECT_NAME(parent_object_id)) + N' DROP CONSTRAINT ' + QUOTENAME(name) + N';'
        FROM sys.foreign_keys WHERE schema_id = SCHEMA_ID('{schema}');
        SELECT @sql += N'DROP TABLE [{schema}].' + QUOTENAME(name) + N';' FROM sys.tables WHERE schema_id = SCHEMA_ID('{schema}');
        EXEC sp_executesql @sql;";

    /// <summary>What the module's tables were, one statement at a time, without EF's own bookkeeping.</summary>
    private static IEnumerable<string> OldTables(DbContext module)
    {
        var last = module.Database.GetMigrations().Last(id => string.CompareOrdinal(id, FirstPatchedMonth) < 0);
        return module.GetService<IMigrator>().GenerateScript(null, last, MigrationsSqlGenerationOptions.NoTransactions)
            .ReplaceLineEndings("\n").Split("\nGO\n")
            .Where(step => step.Trim().Length > 0 && !step.Contains("__EFMigrationsHistory") && !step.Contains("outbox_messages"));
    }

    /// <summary>Migrations name the shared tables; this gym has its own.</summary>
    private static string InGym(string sql, GymRegistration gym) => SchemaCreator.PerGymModuleSchemas.Aggregate(sql, (text, module) => text
        .Replace($"[{module}].", $"[{gym.SchemaPrefix}_{module}].")
        .Replace($"N'{module}'", $"N'{gym.SchemaPrefix}_{module}'")
        .Replace($"N'[{module}]", $"N'[{gym.SchemaPrefix}_{module}]"));

    private async Task<List<string>> TablesOfAsync(GymRegistration gym) =>
        [.. await LinesAsync(Columns(gym.SchemaPrefix)), .. await LinesAsync(Indexes(gym.SchemaPrefix))];

    private static string Columns(string gym) => $@"
        SELECT CONCAT(SUBSTRING(TABLE_SCHEMA, {gym.Length + 2}, 50), '.', TABLE_NAME, '.', COLUMN_NAME, ' ', DATA_TYPE,
                      '(' + CAST(CHARACTER_MAXIMUM_LENGTH AS varchar(10)) + ')',
                      CASE WHEN DATA_TYPE = 'decimal' THEN CONCAT('(', NUMERIC_PRECISION, ',', NUMERIC_SCALE, ')') END,
                      ' NULL=', IS_NULLABLE)
        FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA LIKE '{gym}[_]%'";

    /// <summary>What must stay unique and what is looked up fast; the names do not matter.</summary>
    private static string Indexes(string gym) => $@"
        SELECT CONCAT(SUBSTRING(s.name, {gym.Length + 2}, 50), '.', t.name, CASE WHEN i.is_unique = 1 THEN ' one per ' ELSE ' index ' END,
                      STRING_AGG(CAST(c.name AS nvarchar(max)), ',') WITHIN GROUP (ORDER BY ic.key_ordinal), ' ' + i.filter_definition)
        FROM sys.indexes i
        JOIN sys.tables t ON t.object_id = i.object_id
        JOIN sys.schemas s ON s.schema_id = t.schema_id
        JOIN sys.index_columns ic ON ic.object_id = i.object_id AND ic.index_id = i.index_id
        JOIN sys.columns c ON c.object_id = ic.object_id AND c.column_id = ic.column_id
        WHERE s.name LIKE '{gym}[_]%'
        GROUP BY s.name, t.name, i.index_id, i.is_unique, i.filter_definition";

    private async Task<List<string>> LinesAsync(string sql)
    {
        await using var connection = new SqlConnection(Factory.ConnectionString);
        await connection.OpenAsync();
        await using var command = new SqlCommand(sql, connection);
        await using var reader = await command.ExecuteReaderAsync();
        var lines = new List<string>();
        while (await reader.ReadAsync())
            lines.Add(reader.GetString(0));
        return lines;
    }
}
