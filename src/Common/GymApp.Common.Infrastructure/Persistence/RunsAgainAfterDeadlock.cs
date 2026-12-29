using Microsoft.Data.SqlClient;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore.Storage;

namespace GymApp.Common.Infrastructure.Persistence;

/// <summary>
/// Two requests that each hold a row the other one waits for (a deadlock): SQL Server undoes one of
/// them, whole, and asks to run it again. A read or a save it stopped is run again, so the person
/// gets their answer. Nothing else is repeated.
/// </summary>
public sealed class RunsAgainAfterDeadlock : ExecutionStrategy
{
    /// <summary>SQL Server: "was deadlocked on lock resources … Rerun the transaction".</summary>
    private const int DeadlockVictim = 1205;

    private const int MostRepeats = 6;
    private static readonly TimeSpan LongestWait = TimeSpan.FromMilliseconds(500);

    public RunsAgainAfterDeadlock(ExecutionStrategyDependencies dependencies)
        : base(dependencies, MostRepeats, LongestWait)
    {
    }

    protected override bool ShouldRetryOn(Exception exception) => exception is SqlException { Number: DeadlockVictim };

    /// <summary>A short wait, not the same for everyone, so the same two do not meet again.</summary>
    protected override TimeSpan? GetNextDelay(Exception lastException) =>
        ExceptionsEncountered.Count > MostRepeats
            ? null
            : TimeSpan.FromMilliseconds(Random.Shared.Next(10, 60 * ExceptionsEncountered.Count));
}

public static class RunsAgainAfterDeadlockOptions
{
    public static SqlServerDbContextOptionsBuilder RunAgainAfterDeadlock(this SqlServerDbContextOptionsBuilder sql) =>
        sql.ExecutionStrategy(dependencies => new RunsAgainAfterDeadlock(dependencies));
}
