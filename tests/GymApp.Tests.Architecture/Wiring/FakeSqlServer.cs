using System.Data;
using System.Data.Common;
using System.Reflection;
using System.Text.RegularExpressions;
using GymApp.Common.Application.Tenancy;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Diagnostics;

namespace GymApp.Tests.Architecture.Wiring;

/// <summary>One query as it would have gone to SQL Server.</summary>
internal sealed record SentQuery(string Sql, IReadOnlyList<object?> Parameters);

/// <summary>
/// Stands in for SQL Server so a repository's real EF query runs with no database: nothing is
/// connected to, every query is written down in <see cref="Queries"/> and answered with the rows
/// from <see cref="RowsFor"/>. A row is column name to value; a column left out is NULL, and so is
/// a joined table's column with a name already taken.
/// </summary>
internal sealed class FakeSqlServer
{
    private readonly List<SentQuery> _queries = new();

    public IReadOnlyList<SentQuery> Queries => _queries;

    /// <summary>The rows a query gets back, chosen by its SQL. None by default.</summary>
    public Func<string, IEnumerable<Dictionary<string, object>>> RowsFor { get; set; } = _ => [];

    /// <summary>
    /// The class in <paramref name="infrastructure"/> that implements <typeparamref name="TContract"/>,
    /// over its module's real DbContext and this fake server. Its other dependencies are given as is.
    /// </summary>
    public TContract Create<TContract>(Assembly infrastructure, params object[] otherDependencies)
    {
        var type = infrastructure.GetTypes().Single(t => t.IsClass && typeof(TContract).IsAssignableFrom(t));
        var contextType = type.GetConstructors().Single().GetParameters()[0].ParameterType;
        Context = CreateContext(contextType);
        return (TContract)Activator.CreateInstance(type, [Context, .. otherDependencies])!;
    }

    /// <summary>The DbContext behind the last created class.</summary>
    public DbContext Context { get; private set; } = null!;

    private DbContext CreateContext(Type contextType)
    {
        var builder = (DbContextOptionsBuilder)Activator.CreateInstance(
            typeof(DbContextOptionsBuilder<>).MakeGenericType(contextType))!;
        builder.UseSqlServer("Server=none").AddInterceptors(new NeverConnects(), new Answers(this));

        var takesTenant = contextType.GetConstructors().Single().GetParameters().Length == 2;
        object[] arguments = takesTenant ? [builder.Options, SharedSchemas()] : [builder.Options];
        return (DbContext)Activator.CreateInstance(contextType, arguments)!;
    }

    private static ITenantContext SharedSchemas()
    {
        var tenant = Substitute.For<ITenantContext>();
        tenant.SchemaFor(Arg.Any<string>()).Returns(call => call.Arg<string>());
        return tenant;
    }

    private DataTableReader Answer(DbCommand command)
    {
        _queries.Add(new SentQuery(
            command.CommandText, command.Parameters.Cast<DbParameter>().Select(p => p.Value).ToList()));

        var table = new DataTable();
        if (command.CommandText.StartsWith("SELECT COUNT(*)", StringComparison.Ordinal))
        {
            table.Columns.Add("Count", typeof(int));
            table.Rows.Add(0);
            return table.CreateDataReader();
        }

        foreach (var column in SelectedColumns(command.CommandText))
            table.Columns.Add(table.Columns.Contains(column) ? $"joined {column}" : column, typeof(object));
        foreach (var row in RowsFor(command.CommandText))
            table.Rows.Add(table.Columns.Cast<DataColumn>().Select(c => row.GetValueOrDefault(c.ColumnName)).ToArray());
        return table.CreateDataReader();
    }

    // "SELECT TOP(1) [s].[Id], [s].[Name] AS [N] FROM ..." reads as "Id", "N".
    private static IEnumerable<string> SelectedColumns(string sql)
    {
        var list = sql[..sql.IndexOf("FROM", StringComparison.Ordinal)];
        return Regex.Matches(list, @"\[(?<name>\w+)\]\s*(?:,|$)").Select(m => m.Groups["name"].Value);
    }

    private sealed class NeverConnects : DbConnectionInterceptor
    {
        public override ValueTask<InterceptionResult> ConnectionOpeningAsync(
            DbConnection connection, ConnectionEventData eventData, InterceptionResult result, CancellationToken cancellationToken = default) =>
            ValueTask.FromResult(InterceptionResult.Suppress());
    }

    private sealed class Answers(FakeSqlServer server) : DbCommandInterceptor
    {
        public override ValueTask<InterceptionResult<DbDataReader>> ReaderExecutingAsync(
            DbCommand command, CommandEventData eventData, InterceptionResult<DbDataReader> result, CancellationToken cancellationToken = default) =>
            ValueTask.FromResult(InterceptionResult<DbDataReader>.SuppressWithResult(server.Answer(command)));
    }
}
