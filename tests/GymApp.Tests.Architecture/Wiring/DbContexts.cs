using GymApp.Common.Application.Tenancy;
using Microsoft.EntityFrameworkCore;

namespace GymApp.Tests.Architecture.Wiring;

/// <summary>The product's DbContexts with their real table mapping and no database behind them.</summary>
internal static class DbContexts
{
    /// <summary>Every DbContext of the server: one per module, plus the outbox, the list of gyms and the feature flags.</summary>
    public static IReadOnlyList<Type> All { get; } = BaseTest.InfrastructureAssemblies
        .SelectMany(assembly => assembly.GetTypes())
        .Where(type => type is { IsClass: true, IsAbstract: false } && typeof(DbContext).IsAssignableFrom(type))
        .OrderBy(type => type.Name, StringComparer.Ordinal)
        .ToList();

    public static DbContext Create(Type contextType, Action<DbContextOptionsBuilder>? arrange = null)
    {
        var builder = (DbContextOptionsBuilder)Activator.CreateInstance(
            typeof(DbContextOptionsBuilder<>).MakeGenericType(contextType))!;
        builder.UseSqlServer("Server=none");
        arrange?.Invoke(builder);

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
}
