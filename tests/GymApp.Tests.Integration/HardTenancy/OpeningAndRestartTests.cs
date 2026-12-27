using System.Net;
using System.Net.Http.Json;
using GymApp.Common.Application.Tenancy;
using GymApp.Common.Infrastructure.Tenancy.Provisioning;
using GymApp.Modules.Billing.Infrastructure.Data;
using GymApp.Tests.Integration.Abstractions;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.Data.SqlClient;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.HardTenancy;

/// <summary>Opening a gym, closing it, and what a new deploy does to the gyms already there.</summary>
public sealed class OpeningAndRestartTests : HardTenancyTest
{
    public OpeningAndRestartTests(HardTenancyWebAppFactory factory) : base(factory) { }

    private async Task RestartAsync()
    {
        await using var restarted = Factory.WithWebHostBuilder(_ => { });
        await HardTenancyWebAppFactory.PauseSchedulerAsync(restarted.Services);
    }

    private async Task<int> CountAsync(string sql) => Convert.ToInt32(await ScalarAsync(sql));

    private Task<int> TablesOfAsync(GymRegistration gym) => CountAsync(
        $"SELECT COUNT(*) FROM sys.tables t JOIN sys.schemas s ON s.schema_id = t.schema_id WHERE s.name LIKE '{gym.SchemaPrefix}[_]%'");

    [Fact]
    public async Task A_new_gym_gets_every_module_and_no_two_gyms_share_a_place()
    {
        var (first, second) = (await OpenGymAsync(), await OpenGymAsync());

        first.SchemaPrefix.Should().NotBe(second.SchemaPrefix);
        foreach (var gym in new[] { first, second })
        {
            var schemas = await CountAsync($@"SELECT COUNT(DISTINCT s.name) FROM sys.tables t
                JOIN sys.schemas s ON s.schema_id = t.schema_id WHERE s.name LIKE '{gym.SchemaPrefix}[_]%'");
            schemas.Should().Be(SchemaCreator.PerGymModuleSchemas.Count);
        }
    }

    [Fact]
    public async Task A_deleted_gym_takes_all_its_tables_with_it_and_nobody_elses()
    {
        var (deleted, stays) = (await OpenGymAsync(), await OpenGymAsync());
        await Factory.SaveAsync(stays, BillingRecords.Payment(stays, 700m));

        (await AdminClient().DeleteAsync($"api/v1/admin/gyms/{deleted.GymId}")).EnsureSuccessStatusCode();

        (await TablesOfAsync(deleted)).Should().Be(0);
        (await AdminClient().GetAsync($"api/v1/gyms/{deleted.GymId}")).StatusCode.Should().Be(HttpStatusCode.NotFound);
        using var scope = Factory.ScopeFor(stays);
        (await scope.ServiceProvider.GetRequiredService<BillingDbContext>().Payments.CountAsync()).Should().Be(1);
    }

    // It used to stay listed as an active gym with half its tables, which every job then stumbled on.
    [Fact]
    public async Task A_gym_that_could_not_be_opened_leaves_nothing_behind()
    {
        const string gymsAndSchemas = "SELECT (SELECT COUNT(*) FROM gyms_registry.gyms) + (SELECT COUNT(*) FROM sys.schemas)";
        await OpenGymAsync();
        var before = await CountAsync(gymsAndSchemas);

        await using (await BrokenTable.TakeAsync(ExecuteSqlAsync, "billing", "plan_features"))
            await FluentActions.Awaiting(() => OpenGymAsync()).Should().ThrowAsync<Exception>();

        (await CountAsync(gymsAndSchemas)).Should().Be(before);
        (await TablesOfAsync(await OpenGymAsync())).Should().BeGreaterThan(0, "the next gym opens as usual");
    }

    [Fact]
    public async Task A_deploy_brings_a_gym_from_an_older_version_up_to_date_and_keeps_its_data()
    {
        var gym = await OpenGymAsync();
        var g = gym.SchemaPrefix;
        await Factory.SaveAsync(gym, BillingRecords.Payment(gym, 700m));
        await ExecuteSqlAsync($@"
            DROP TABLE {g}_scheduling.session_voice_notes;
            DROP TABLE {g}_progress.progress_goals;
            DROP TABLE {g}_outbox.outbox_message_consumers;
            ALTER TABLE {g}_scheduling.sessions DROP COLUMN DisputeReason, DayLabel;
            UPDATE gyms_registry.gyms SET GymCode = NULL WHERE GymId = '{gym.GymId}';");

        await RestartAsync();

        foreach (var table in new[] { "scheduling.session_voice_notes", "progress.progress_goals", "outbox.outbox_message_consumers" })
            (await ScalarAsync($"SELECT OBJECT_ID('{g}_{table}', 'U')")).Should().NotBe(DBNull.Value, table);
        foreach (var column in new[] { "DisputeReason", "DayLabel" })
            (await ScalarAsync($"SELECT COL_LENGTH('{g}_scheduling.sessions', '{column}')")).Should().NotBe(DBNull.Value, column);
        (await ScalarAsync($"SELECT GymCode FROM gyms_registry.gyms WHERE GymId = '{gym.GymId}'")).Should().Be(gym.GymCode);
        (await CountAsync($"SELECT COUNT(*) FROM {g}_billing.payments")).Should().Be(1);
    }

    // The yearly repair put the gym back on the plan of its first contract (or on Free, 25 members).
    [Fact]
    public async Task A_gym_whose_subscription_year_ran_out_keeps_its_plan_after_a_deploy()
    {
        var gym = await OpenGymAsync();
        await RunJobAsync("ProcessOutboxMessagesJob");
        var subscriptions = $"{gym.SchemaPrefix}_billing.gym_subscriptions";
        var plan = await ScalarAsync($"SELECT PlanId FROM {subscriptions}");
        await ExecuteSqlAsync($"UPDATE {subscriptions} SET ExpiresAt = DATEADD(DAY, -1, SYSUTCDATETIME())");

        await RestartAsync();

        (await ScalarAsync($"SELECT PlanId FROM {subscriptions} WHERE IsActive = 1 AND ExpiresAt > SYSUTCDATETIME()")).Should().Be(plan);
    }

    // Every start put the built-in switches of each plan back.
    [Fact]
    public async Task A_deploy_keeps_what_the_super_admin_switched_off_in_a_plan()
    {
        var gym = await OpenGymAsync();
        var admin = AdminClient();
        var builtIn = (await GetDataAsync(admin, "api/v1/admin/plans/feature-matrix")).GetProperty("matrix").EnumerateArray()
            .First(cell => cell.GetProperty("isEnabled").GetBoolean());
        var (plan, feature) = (builtIn.GetProperty("planId").GetGuid(), builtIn.GetProperty("featureId").GetGuid());
        Task SwitchAsync(bool isEnabled) =>
            admin.PutAsJsonAsync($"api/v1/admin/plans/{plan}/features/{feature}", new { isEnabled }).ShouldBeAsync(HttpStatusCode.NoContent);
        await SwitchAsync(false);

        await RestartAsync();

        foreach (var billing in new[] { "billing", $"{gym.SchemaPrefix}_billing" })
            (await ScalarAsync($"SELECT IsEnabled FROM {billing}.plan_features WHERE PlanId = '{plan}' AND FeatureId = '{feature}'"))
                .Should().Be(false, billing);
        await SwitchAsync(true);
    }

    [Fact]
    public async Task An_owner_adds_a_gym_for_themselves_only()
    {
        var (me, someoneElse) = (Guid.NewGuid(), Guid.NewGuid());
        static object Gym(Guid ownerId) => new { gymId = Guid.NewGuid(), ownerId, name = "Branch", slug = $"b-{Guid.NewGuid():N}"[..20] };

        (await OwnerClient(me).PostAsJsonAsync($"api/v1/owners/{someoneElse}/gyms", Gym(someoneElse)))
            .StatusCode.Should().Be(HttpStatusCode.Forbidden);
        (await OwnerClient(me).PostAsJsonAsync($"api/v1/owners/{me}/gyms", Gym(someoneElse)))
            .StatusCode.Should().Be(HttpStatusCode.BadRequest);
        (await OwnerClient(me).PostAsJsonAsync($"api/v1/owners/{me}/gyms", Gym(me))).EnsureSuccessStatusCode();
        (await OwnerClient(Guid.NewGuid(), me).PostAsJsonAsync($"api/v1/owners/{me}/gyms", Gym(me))).EnsureSuccessStatusCode();
        (await AdminClient().PostAsJsonAsync($"api/v1/owners/{someoneElse}/gyms", Gym(someoneElse))).EnsureSuccessStatusCode();
    }

    /// <summary>Starts a second server on another database of the same machine.</summary>
    private WebApplicationFactory<Program> ServerOn(string database, bool setsUpItself) => Factory.WithWebHostBuilder(host =>
        host.ConfigureAppConfiguration((_, config) => config.AddInMemoryCollection(new Dictionary<string, string?>
        {
            ["ConnectionStrings:Database"] =
                new SqlConnectionStringBuilder(Factory.ConnectionString) { InitialCatalog = database }.ConnectionString,
            ["Database:AutoMigrate"] = setsUpItself.ToString(),
        })));

    // Going on would leave every old gym's data behind in tables nobody reads any more.
    [Fact]
    public async Task The_server_refuses_to_start_over_a_database_where_gyms_still_share_tables()
    {
        await ExecuteSqlAsync("CREATE DATABASE old_shared");
        await ExecuteSqlAsync("EXEC old_shared..sp_executesql N'CREATE SCHEMA training'");
        await ExecuteSqlAsync("CREATE TABLE old_shared.training.workouts (Id int)");
        await using var server = ServerOn("old_shared", setsUpItself: true);

        FluentActions.Invoking(() => server.Services).Should().Throw<InvalidOperationException>().WithMessage("*legacy soft-tenancy data*");
        (await ScalarAsync("SELECT OBJECT_ID('old_shared.dbo.__tenancy_version', 'U')")).Should().Be(DBNull.Value);
    }

    [Fact]
    public async Task An_empty_database_is_only_set_up_when_the_server_is_told_to()
    {
        await ExecuteSqlAsync("CREATE DATABASE empty_one");
        await using var server = ServerOn("empty_one", setsUpItself: false);

        FluentActions.Invoking(() => server.Services).Should().Throw<InvalidOperationException>().WithMessage("*Database:AutoMigrate*");
    }
}
