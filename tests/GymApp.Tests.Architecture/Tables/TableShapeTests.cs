using FluentAssertions;
using GymApp.Tests.Architecture.Wiring;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore.Metadata;

namespace GymApp.Tests.Architecture.Tables;

/// <summary>
/// The tables a gym gets when it opens, next to what was agreed (the files in Approved). A gym's
/// tables are made once, from this mapping, and a later deploy does not remake them.
/// </summary>
public class TableShapeTests : BaseTest
{
    private const string HowToApprove =
        "the tables of {0} changed. Gyms already open keep their old tables: write a schema patch for them (see " +
        "DatabaseInitializer and *SchemaPatch.cs) and a migration, then approve the new shape by running this test " +
        "with APPROVE_TABLES=1 and committing the file";

    private static readonly string Folder = Path.Combine(RepoRoot, "tests", "GymApp.Tests.Architecture", "Tables", "Approved");

    public static IEnumerable<object[]> Contexts() => DbContexts.All.Select(type => new object[] { type.Name });

    [Theory]
    [MemberData(nameof(Contexts))]
    public void A_new_gym_gets_the_agreed_tables(string context)
    {
        var file = Path.Combine(Folder, $"{context}.sql");
        var tables = Named(context).Database.GenerateCreateScript().ReplaceLineEndings("\n").Trim() + "\n";
        if (Environment.GetEnvironmentVariable("APPROVE_TABLES") == "1")
            File.WriteAllText(file, tables);

        var agreed = File.Exists(file) ? File.ReadAllText(file).ReplaceLineEndings("\n") : "";
        tables.Should().Be(agreed, HowToApprove, context);
    }

    // One module reads another's table through a small copy of its mapping. A column renamed on the
    // owner's side only shows when a real gym opens the page.
    [Fact]
    public void A_table_read_by_another_module_has_the_columns_that_module_expects()
    {
        var models = DbContexts.All.Select(type => DbContexts.Create(type).GetService<IDesignTimeModel>().Model.GetRelationalModel()).ToList();
        var owned = Columns(models, isOwner: true).ToHashSet();
        var expected = Columns(models, isOwner: false).ToList();

        expected.Should().NotBeEmpty();
        expected.Distinct().Except(owned).Should().BeEmpty("a table's owner decides its columns");
    }

    private static IEnumerable<string> Columns(IEnumerable<IRelationalModel> models, bool isOwner) =>
        from model in models
        from table in model.Tables
        where table.IsExcludedFromMigrations != isOwner
        from column in table.Columns
        select $"{table.Schema}.{table.Name}.{column.Name} {column.StoreType}";

    private static DbContext Named(string context) => DbContexts.Create(DbContexts.All.Single(type => type.Name == context));
}
