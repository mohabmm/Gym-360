using GymApp.Common.Infrastructure.Tenancy.Provisioning;
using GymApp.Common.Infrastructure.Tenancy.Registry;
using GymApp.Tests.Integration.Abstractions;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.Pt;

/// <summary>A gym opened before this release gets the new columns at the next deploy, without losing anything.</summary>
public sealed class NoticesAndFeelSchemaPatchTests : BaseIntegrationTest
{
    private readonly string _gym = $"g{Random.Shared.Next(900000, 999999)}";

    public NoticesAndFeelSchemaPatchTests(IntegrationTestWebAppFactory factory)
        : base(factory) { }

    private Task RunAsync(string sql) =>
        Scope.ServiceProvider.GetRequiredService<TenantRegistryDbContext>().Database.ExecuteSqlRawAsync(sql);

    private Task<int> CountAsync(string from) =>
        Scope.ServiceProvider.GetRequiredService<TenantRegistryDbContext>().Database
            .SqlQueryRaw<int>($"SELECT COUNT(*) AS Value FROM {from}").SingleAsync();

    [Fact]
    public async Task An_old_gym_keeps_its_news_as_already_told_and_takes_a_log_without_a_rating()
    {
        await RunAsync($@"
EXEC('CREATE SCHEMA [{_gym}_gyms]');
EXEC('CREATE SCHEMA [{_gym}_scheduling]');
CREATE TABLE [{_gym}_gyms].[announcements] (Title nvarchar(50) NOT NULL, PublishedAt datetime2 NULL);
CREATE TABLE [{_gym}_scheduling].[session_member_logs] (Rating int NOT NULL, PerceivedExertion int NOT NULL, Satisfaction int NOT NULL);
INSERT INTO [{_gym}_gyms].[announcements] VALUES (N'out', '2026-12-01'), (N'draft', NULL);
INSERT INTO [{_gym}_scheduling].[session_member_logs] VALUES (4, 7, 5);");

        await RunAsync(NoticesAndFeelSchemaPatch.Sql);
        await RunAsync(NoticesAndFeelSchemaPatch.Sql); // the next deploy: nothing left to do
        await RunAsync($"INSERT INTO [{_gym}_scheduling].[session_member_logs] VALUES (NULL, 9, NULL);");

        (await CountAsync($"[{_gym}_gyms].[announcements] WHERE NotifiedAt = PublishedAt")).Should().Be(1);
        (await CountAsync($"[{_gym}_gyms].[announcements] WHERE NotifiedAt IS NULL")).Should().Be(1);
        (await CountAsync($"[{_gym}_scheduling].[session_member_logs] WHERE Rating = 4 AND Satisfaction = 5")).Should().Be(1);
    }
}
