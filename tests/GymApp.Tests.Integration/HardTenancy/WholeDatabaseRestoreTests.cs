using System.Net.Http.Json;
using GymApp.Common.Application.Backup;
using GymApp.Tests.Integration.Backup;
using Microsoft.AspNetCore.Hosting;
using Microsoft.Data.SqlClient;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.HardTenancy;

/// <summary>The daily copy of the database as it is deployed, every module and an open gym in it.</summary>
public sealed class WholeDatabaseRestoreTests(HardTenancyWebAppFactory factory) : HardTenancyTest(factory)
{
    private const string RowsOfEveryTable = """
        SELECT STRING_AGG(CONVERT(nvarchar(max), CONCAT(s.name, '.', t.name, '=', r.rows)), '; ') WITHIN GROUP (ORDER BY s.name, t.name)
        FROM sys.tables t
        JOIN sys.schemas s ON s.schema_id = t.schema_id
        CROSS APPLY (SELECT SUM(p.rows) AS rows FROM sys.partitions p WHERE p.object_id = t.object_id AND p.index_id IN (0, 1)) r
        """;

    private Task<object?> InAsync(string database, string sql) => SqlAsync($"EXEC {database}..sp_executesql N'{sql.Replace("'", "''")}'");

    [Fact]
    public async Task It_restores_sound_with_every_table_and_every_row()
    {
        await SqlAsync("CREATE DATABASE whole_gym");
        await using var server = Factory.WithWebHostBuilder(host => host.ConfigureAppConfiguration((_, config) =>
            config.AddInMemoryCollection(new Dictionary<string, string?>
            {
                ["ConnectionStrings:Database"] =
                    new SqlConnectionStringBuilder(Factory.ConnectionString) { InitialCatalog = "whole_gym" }.ConnectionString,
            })));
        await HardTenancyWebAppFactory.PauseSchedulerAsync(server.Services);
        var admin = server.CreateClient();
        admin.DefaultRequestHeaders.Authorization = AdminClient().DefaultRequestHeaders.Authorization;
        (await admin.PostAsJsonAsync("api/v1/gyms", new
        {
            ownerId = Guid.NewGuid(),
            name = "جيم للتجربة",
            autoApprove = true,
            address = new { street = "Street 90", city = "New Cairo", state = "Cairo", country = "Egypt", zipCode = "11835" },
            contact = new { email = "gym@test.com", phone = "+201234567890" },
        })).EnsureSuccessStatusCode();

        await server.Services.GetRequiredService<IDatabaseBackup>().TakeAsync("whole.bak", DateTime.UtcNow, default);
        await SqlAsync(RestoredCopy.Sql("/var/opt/mssql/backup/whole.bak", "whole_gym", "whole_gym_restored"));

        await SqlAsync("DBCC CHECKDB (whole_gym_restored) WITH NO_INFOMSGS"); // throws when anything is damaged
        var restored = (string)(await InAsync("whole_gym_restored", RowsOfEveryTable))!;
        restored.Should().Be((string)(await InAsync("whole_gym", RowsOfEveryTable))!);
        restored.Should().Contain("gyms_registry.gyms=1").And.Contain("g1_billing.");
    }
}
