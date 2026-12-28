using DotNet.Testcontainers.Builders;
using GymApp.Common.Application.Speech;
using GymApp.Common.Application.Tenancy;
using GymApp.Common.Domain;
using GymApp.Tests.Integration.Abstractions;
using MediatR;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.AspNetCore.TestHost;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;
using Quartz;
using StackExchange.Redis;
using Testcontainers.MsSql;
using Testcontainers.Redis;

namespace GymApp.Tests.Integration.HardTenancy;

/// <summary>
/// The server exactly as it is deployed: Tenancy:Mode=Hard on an empty database that the startup
/// code has to fill by itself. The other integration tests run in Soft mode, where every gym
/// shares one set of tables, so nothing about keeping gyms apart shows there.
/// The background scheduler is paused: tests run a job with <see cref="BackgroundJob"/> when they need it.
/// </summary>
public sealed class HardTenancyWebAppFactory : WebApplicationFactory<Program>, IAsyncLifetime
{
    private readonly MsSqlContainer _database = new MsSqlBuilder()
        .WithImage("mcr.microsoft.com/mssql/server:2022-latest")
        .WithPassword("Integration_Test_P@ss2024!")
        .WithWaitStrategy(Wait.ForUnixContainer().UntilPortIsAvailable(1433))
        .Build();

    private readonly RedisContainer _redis = new RedisBuilder().WithImage("redis:7-alpine").Build();

    public ScriptedTranscriber Transcriber { get; } = new();

    private static readonly string? MutEnv = Environment.GetEnvironmentVariable("MUT_SQL");
    private static readonly string MutDb = "muth_" + Guid.NewGuid().ToString("N");
    public string ConnectionString => MutEnv == null ? _database.GetConnectionString() : MutEnv + ";Database=" + MutDb;
    private string MutRedis => MutEnv == null ? _redis.GetConnectionString() : Environment.GetEnvironmentVariable("MUT_REDIS")!;
    private static async Task MutCreate() { await using var c = new Microsoft.Data.SqlClient.SqlConnection(MutEnv + ";Database=master"); await c.OpenAsync(); await using var q = c.CreateCommand(); q.CommandText = "CREATE DATABASE " + MutDb; await q.ExecuteNonQueryAsync(); }

    public HardTenancyWebAppFactory() =>
        // Read before the host is built (see IntegrationTestWebAppFactory).
        Environment.SetEnvironmentVariable(
            "Jwt__SecretKey", "integration-tests-only-jwt-secret-key-not-for-production-use");

    protected override void ConfigureWebHost(IWebHostBuilder builder)
    {
        builder.UseEnvironment("Staging");
        builder.ConfigureAppConfiguration((_, config) => config.AddInMemoryCollection(new Dictionary<string, string?>
        {
            ["ConnectionStrings:Database"] = ConnectionString,
            ["ConnectionStrings:Redis"] = MutRedis,
            ["Tenancy:Mode"] = "Hard",
            ["Database:AutoMigrate"] = "true",
            ["FeatureFlags:DefaultPreset"] = "business",
        }));
        builder.ConfigureTestServices(services =>
        {
            services.AddTransient<INotificationHandler<UnsavablePayment>, UnsavablePaymentHandler>();
            services.RemoveAll<ISpeechTranscriber>();
            services.AddSingleton<ISpeechTranscriber>(Transcriber);
            services.RemoveAll<IConnectionMultiplexer>();
            services.AddSingleton<IConnectionMultiplexer>(_ => ConnectionMultiplexer.Connect(MutRedis));
        });
    }

    public async Task InitializeAsync()
    {
        if (MutEnv == null) { await _database.StartAsync(); await _redis.StartAsync(); } else await MutCreate();
        await PauseSchedulerAsync(Services);
    }

    public static async Task PauseSchedulerAsync(IServiceProvider services)
    {
        var scheduler = await services.GetRequiredService<ISchedulerFactory>().GetScheduler();
        await scheduler.Standby();
    }

    /// <summary>A scope whose per-gym contexts read and write this gym's own tables.</summary>
    public IServiceScope ScopeFor(GymRegistration gym)
    {
        var scope = Services.CreateScope();
        scope.ServiceProvider.GetRequiredService<ITenantContextAccessor>()
            .Set(gym.GymId, gym.SchemaPrefix, isOwnerScope: false);
        return scope;
    }

    public new async Task DisposeAsync()
    {
        await _database.DisposeAsync();
        await _redis.DisposeAsync();
        await base.DisposeAsync();
    }
}

/// <summary>Runs alone, after the Soft-mode suite, so only one database server is under load at a time.</summary>
[CollectionDefinition(nameof(HardTenancyCollection), DisableParallelization = true)]
public sealed class HardTenancyCollection : ICollectionFixture<HardTenancyWebAppFactory>;

/// <summary>Speech to text under the test's control: off until a test says what it answers.</summary>
public sealed class ScriptedTranscriber : ISpeechTranscriber
{
    public Func<Task<Result<string>>>? Answer { get; set; }

    public bool IsConfigured => Answer is not null;

    /// <summary>How long the last recording it was given to listen to is, in bytes.</summary>
    public int Heard { get; private set; }

    public Task<Result<string>> TranscribeAsync(SpeechAudio audio, CancellationToken cancellationToken = default)
    {
        Heard = audio.Content.Length;
        return Answer!();
    }
}
