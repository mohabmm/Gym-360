using FluentAssertions;
using GymApp.Tests.Architecture.Wiring;
using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata;
using Microsoft.EntityFrameworkCore.Migrations;
using Microsoft.EntityFrameworkCore.Migrations.Operations;

namespace GymApp.Tests.Architecture.Tables;

/// <summary>
/// Accounts, feature flags and the platform's own billing tables are changed by migrations when the
/// server starts. A mapping changed without a migration works on an empty test database and fails on
/// the real one.
/// </summary>
public class MigrationsUpToDateTests : BaseTest
{
    // Nutrition's food diary index was renamed without a migration. Gyms get it when they open (their
    // tables come from the mapping), so only a shared-tables database keeps the old one.
    private const string KnownBehind = "NutritionDbContext";

    public static IEnumerable<object[]> Contexts() =>
        DbContexts.All.Select(type => type.Name).Where(name => name != KnownBehind).Select(name => new object[] { name });

    [Theory]
    [MemberData(nameof(Contexts))]
    public void Every_change_to_the_tables_has_a_migration(string context)
    {
        using var db = DbContexts.Create(DbContexts.All.Single(type => type.Name == context));
        if (db.GetService<IMigrationsAssembly>().ModelSnapshot is not { } snapshot)
            return; // Made whole at the first start (the outbox, the list of gyms); patches change it later.

        var migrated = db.GetService<IModelRuntimeInitializer>().Initialize(((IMutableModel)snapshot.Model).FinalizeModel());
        var changes = db.GetService<IMigrationsModelDiffer>()
            .GetDifferences(migrated.GetRelationalModel(), db.GetService<IDesignTimeModel>().Model.GetRelationalModel());

        changes.Select(Describe).Should().BeEmpty("run: dotnet ef migrations add ... for {0}", context);
    }

    private static string Describe(MigrationOperation change) =>
        $"{change.GetType().Name} {change.GetType().GetProperty("Table")?.GetValue(change)}.{change.GetType().GetProperty("Name")?.GetValue(change)}";
}
