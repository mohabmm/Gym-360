using GymApp.Common.Application.Tenancy;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.AspNetCore.TestHost;
using Microsoft.Data.SqlClient;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Quartz;

namespace GymApp.Tests.Integration.Abstractions;

/// <summary>
/// The server the way it runs in production: Tenancy:Mode=Hard, where every gym has its own
/// database schemas. The rest of the suite runs in Soft mode (one shared schema), so code that
/// forgets to say which gym it works for passes there and finds nothing in production.
///
/// Uses the suite's SQL Server and Redis with a database of its own, so it can't disturb the Soft
/// tests. Started once, on first use, and stopped with the shared factory.
/// </summary>
internal static class HardTenancyHost
{
    private const string DatabaseName = "GymAppHard";
    private static readonly SemaphoreSlim StartOnce = new(1, 1);
    private static WebApplicationFactory<Program>? _host;

    public static async Task<WebApplicationFactory<Program>> GetAsync(IntegrationTestWebAppFactory shared)
    {
        await StartOnce.WaitAsync();
        try
        {
            return _host ??= await StartAsync(shared);
        }
        finally
        {
            StartOnce.Release();
        }
    }

    /// <summary>A scope that works for one gym, the way a request or a background job for it does.</summary>
    public static async Task<IServiceScope> ScopeForGymAsync(this WebApplicationFactory<Program> host, Guid gymId)
    {
        var scope = host.Services.CreateScope();
        var gym = await scope.ServiceProvider.GetRequiredService<IGymRegistry>().FindAsync(gymId)
                  ?? throw new InvalidOperationException($"Gym {gymId} is not registered.");
        scope.ServiceProvider.GetRequiredService<ITenantContextAccessor>()
            .Set(gym.GymId, gym.SchemaPrefix, isOwnerScope: false);
        return scope;
    }

    private static async Task<WebApplicationFactory<Program>> StartAsync(IntegrationTestWebAppFactory shared)
    {
        var connection = new SqlConnectionStringBuilder(
            shared.Services.GetRequiredService<IConfiguration>().GetConnectionString("Database"));
        await CreateDatabaseAsync(connection.ConnectionString);
        connection.InitialCatalog = DatabaseName;

        var host = shared.WithWebHostBuilder(builder =>
        {
            builder.ConfigureAppConfiguration((_, config) => config.AddInMemoryCollection(
                new Dictionary<string, string?>
                {
                    ["ConnectionStrings:Database"] = connection.ConnectionString,
                    ["Tenancy:Mode"] = "Hard",
                    ["Database:AutoMigrate"] = "true",
                }));

            // Quartz looks schedulers up by name in the whole process: without a name of its own this
            // host would hand its jobs to the Soft host's scheduler.
            builder.ConfigureTestServices(services =>
                services.AddQuartz(q => q.SchedulerName = "HardTenancyScheduler"));
        });
        _ = host.Services;
        return host;
    }

    private static async Task CreateDatabaseAsync(string serverConnection)
    {
        await using var connection = new SqlConnection(serverConnection);
        await connection.OpenAsync();
        await using var create = connection.CreateCommand();
        create.CommandText = $"IF DB_ID(N'{DatabaseName}') IS NULL CREATE DATABASE [{DatabaseName}]";
        await create.ExecuteNonQueryAsync();
    }
}
