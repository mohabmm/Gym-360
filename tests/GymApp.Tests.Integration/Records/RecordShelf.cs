using GymApp.Tests.Integration.Abstractions;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.Records;

/// <summary>
/// Puts records in the real database next to the one that is asked for: each neighbour is the same record
/// with one thing different (another gym, another person, the day before). An answer that holds a
/// neighbour shows a person something that is not theirs, or of another day.
/// </summary>
internal sealed class RecordShelf(IServiceProvider services, Type context)
{
    public static RecordShelf Of<TContext>(IntegrationTestWebAppFactory factory) where TContext : DbContext => new(factory.Services, typeof(TContext));

    /// <summary>One record; what its factory method does not take (when it was made, its state) is set by name.</summary>
    public async Task<T> PutAsync<T>(Func<T> make, params (string Name, object? Value)[] with) where T : class
    {
        using var scope = services.CreateScope();
        var db = (DbContext)scope.ServiceProvider.GetRequiredService(context);
        var record = make();
        var entry = db.Add(record);
        foreach (var (name, value) in with)
            entry.Property(name).CurrentValue = value;
        await db.SaveChangesAsync();
        return record;
    }

    /// <summary>One neighbour for each difference.</summary>
    public async Task PutNeighboursAsync<T>(Func<T> make, params (string Name, object? Value)[] differences) where T : class
    {
        foreach (var difference in differences)
            await PutAsync(make, difference);
    }
}

/// <summary>Records are read through the product's own repositories, from the real database.</summary>
public abstract class RecordsTest : BaseIntegrationTest
{
    protected static readonly DateTime Noon = new(2026, 11, 10, 12, 0, 0, DateTimeKind.Utc);
    protected static readonly DateOnly Day = new(2026, 11, 10);

    protected RecordsTest(IntegrationTestWebAppFactory factory) : base(factory) { }

    protected Guid Gym { get; } = Guid.NewGuid();

    protected Guid Member { get; } = Guid.NewGuid();

    protected Guid Coach { get; } = Guid.NewGuid();

    protected static Guid Another => Guid.NewGuid();
}
