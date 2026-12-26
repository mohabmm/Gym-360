using DotNet.Testcontainers.Builders;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.AspNetCore.TestHost;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore.Storage;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;
using StackExchange.Redis;
using Testcontainers.MsSql;
using Testcontainers.Redis;

namespace GymApp.Tests.Integration.Abstractions;

public sealed class IntegrationTestWebAppFactory
    : WebApplicationFactory<Program>, IAsyncLifetime
{
    public const string CiReleaseToken = "integration-tests-ci-release-token";

    private readonly MsSqlContainer _dbContainer = new MsSqlBuilder()
        .WithImage("mcr.microsoft.com/mssql/server:2022-latest")
        .WithPassword("Integration_Test_P@ss2024!")
        .WithEnvironment("ACCEPT_EULA", "Y")
        .WithWaitStrategy(Wait.ForUnixContainer().UntilPortIsAvailable(1433))
        .Build();

    private readonly RedisContainer _redisContainer = new RedisBuilder()
        .WithImage("redis:7-alpine")
        .Build();

    public IntegrationTestWebAppFactory()
    {
        // Program.cs fail-fasts on a missing/placeholder JWT secret at line ~67,
        // which runs BEFORE builder.Build(). The factory's ConfigureAppConfiguration
        // delegates only execute at Build() time, so an in-memory override is invisible
        // to that pre-Build check. An environment variable, however, IS read by
        // WebApplication.CreateBuilder's eagerly-registered EnvironmentVariables
        // provider. Set it in the ctor — which runs before the host is ever built —
        // so the pre-Build validation sees a valid secret. Double-underscore maps to
        // the Jwt:SecretKey config key.
        Environment.SetEnvironmentVariable(
            "Jwt__SecretKey",
            "integration-tests-only-jwt-secret-key-not-for-production-use");

        // The whole suite shares one outbox. At the production pace (20 messages every 10 s) the
        // backlog from earlier tests outgrows the 60 s that outbox-driven tests wait, so drain it
        // fast. The Quartz trigger is built before Build(), so this too must be an env var.
        Environment.SetEnvironmentVariable("Outbox__IntervalInSeconds", "1");
        Environment.SetEnvironmentVariable("Outbox__BatchSize", "200");
    }

    protected override void ConfigureWebHost(IWebHostBuilder builder)
    {
        builder.ConfigureAppConfiguration((context, config) =>
        {
            // Override connection strings to point to Testcontainers
            config.AddInMemoryCollection(new Dictionary<string, string?>
            {
                ["ConnectionStrings:Database"] = MutSlot.Sql,
                ["ConnectionStrings:Redis"] = MutSlot.Redis,
                // Pin tenancy to Soft mode for integration tests.
                ["Tenancy:Mode"] = "Soft",
                // Existing suites exercise every module: gyms default to the all-on preset.
                // Feature-flag tests assign presets explicitly.
                ["FeatureFlags:DefaultPreset"] = "business",
                // Shared secret for the CI-only release-settings endpoint.
                ["Ci:ReleaseToken"] = CiReleaseToken,
                // One shared (Soft) outbox serves the whole suite: drain it in bigger batches so a
                // test's event isn't stuck behind every earlier test's backlog.
                ["Outbox:BatchSize"] = "200",
                // Jwt:SecretKey is set via env var in the ctor — Program.cs validates
                // it before Build(), so an in-memory override here is too late.
            });
        });

        builder.ConfigureTestServices(services =>
        {
            // Replace Redis IConnectionMultiplexer (it's registered as singleton from the original connection string)
            services.RemoveAll<IConnectionMultiplexer>();
            services.AddSingleton<IConnectionMultiplexer>(_ =>
                ConnectionMultiplexer.Connect(MutSlot.Redis));
        });
    }

    public async Task InitializeAsync()
    {
                
        // EnsureCreated for all DbContexts by resolving them from DI.
        // The WebApplicationFactory will have already built the service provider
        // with the overridden connection strings.
        using var scope = Services.CreateScope();

        // Discover all DbContext-derived services and ensure their databases are created.
        var dbContextDescriptors = scope.ServiceProvider
            .GetServices<DbContextOptions>(); // This won't work for per-context options

        // Instead, iterate all service descriptors that are DbContext types
        // by finding registered DbContext types from the service collection.
        // A simpler approach: resolve known public DbContext types and use EnsureCreated.
        var publicContextTypes = new[]
        {
            typeof(GymApp.Modules.Gyms.Infrastructure.Data.GymsDbContext),
            typeof(GymApp.Modules.Training.Infrastructure.Data.TrainingDbContext),
            typeof(GymApp.Modules.Progress.Infrastructure.Persistence.ProgressDbContext),
            typeof(GymApp.Modules.Scheduling.Infrastructure.Persistence.SchedulingDbContext),
            typeof(GymApp.Modules.Nutrition.Infrastructure.Persistence.NutritionDbContext),
            typeof(GymApp.Modules.Communication.Infrastructure.Data.CommunicationDbContext),
            typeof(GymApp.Modules.Billing.Infrastructure.Data.BillingDbContext),
            typeof(GymApp.Modules.Gamification.Infrastructure.Data.GamificationDbContext),
            typeof(GymApp.Common.Infrastructure.Outbox.OutboxDbContext),
            typeof(GymApp.Common.Infrastructure.FeatureFlags.Persistence.FeatureFlagsDbContext),
            typeof(GymApp.Common.Infrastructure.Tenancy.Registry.TenantRegistryDbContext),
        };


        foreach (var contextType in publicContextTypes)
        {
            if (scope.ServiceProvider.GetService(contextType) is DbContext dbContext)
                await EnsureSchemaAsync(dbContext);
        }

        // Identity DbContext is internal — resolve via its unit-of-work interface.
        var identityUow = scope.ServiceProvider
            .GetService<GymApp.Modules.Identity.Application.Abstractions.IIdentityUnitOfWork>();
        if (identityUow is DbContext identityDbContext)
            await identityDbContext.Database.EnsureCreatedAsync();

        await GymApp.Common.Infrastructure.FeatureFlags.FeatureFlagSeeder.SeedAsync(Services);
    }

    private static Task EnsureSchemaAsync(DbContext dbContext) => dbContext switch
    {
        // Has real migrations (and the startup initializer may already have applied them).
        GymApp.Common.Infrastructure.FeatureFlags.Persistence.FeatureFlagsDbContext => dbContext.Database.MigrateAsync(),
        GymApp.Common.Infrastructure.Outbox.OutboxDbContext => EnsureOutboxTablesAsync(dbContext),
        GymApp.Common.Infrastructure.Tenancy.Registry.TenantRegistryDbContext => EnsureRegistryTablesAsync(dbContext),
        _ => dbContext.Database.EnsureCreatedAsync(),
    };

    // EnsureCreatedAsync() no-ops once an earlier context created the
    // shared database, so the outbox schema/table is never made and
    // every event-publishing test fails with
    // "Invalid object name 'outbox.outbox_messages'".
    // OutboxDbContext's model is OutboxMessage only, so per-context
    // CreateTablesAsync() creates exactly outbox.outbox_messages with
    // no cross-context model-merge risk.
    // The startup initializer may already have created gyms_registry (EnsureCreated on a
    // fresh DB); "object already exists" (2714) means there is nothing to do.
    private static async Task EnsureRegistryTablesAsync(DbContext dbContext)
    {
        try
        {
            await EnsureOutboxTablesAsync(dbContext);
        }
        catch (Microsoft.Data.SqlClient.SqlException ex) when (ex.Number == 2714)
        {
        }
    }

    private static async Task EnsureOutboxTablesAsync(DbContext dbContext)
    {
        var creator = dbContext.GetService<IRelationalDatabaseCreator>();
        if (!await creator.ExistsAsync())
            await creator.CreateAsync();
        try { await creator.CreateTablesAsync(); } catch (Microsoft.Data.SqlClient.SqlException ex) when (ex.Number == 2714) { }
    }

    public new async Task DisposeAsync()
    {
                        await base.DisposeAsync();
    }
}

internal static class MutSlot
{
    private static readonly System.IO.FileStream Lock = Take(out Slot);
    private static readonly int Slot;
    public static string Sql => $"Server=localhost,1433;Database=mut_int_{Slot};User Id=sa;Password=Test_P@ss2024!;TrustServerCertificate=True;MultipleActiveResultSets=true";
    public static string Redis => $"localhost:6379,defaultDatabase={Slot + 0}";
    private static System.IO.FileStream Take(out int slot)
    {
        for (var i = 0; ; i = (i + 1) % 7)
        {
            try { slot = i; return new System.IO.FileStream($"/tmp/mut_int_{i}", System.IO.FileMode.OpenOrCreate, System.IO.FileAccess.ReadWrite, System.IO.FileShare.None); }
            catch (System.IO.IOException) { if (i == 6) System.Threading.Thread.Sleep(500); }
        }
    }
}
