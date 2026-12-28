using GymApp.Common.Application.Exceptions;
using Microsoft.Data.SqlClient;
using Microsoft.EntityFrameworkCore;

namespace GymApp.Common.Infrastructure.Persistence;

/// <summary>Turns "a row with this id exists" into <see cref="AlreadySavedException"/> and forgets the unsaved rows.</summary>
public static class FirstCopyWins
{
    /// <summary>SQL Server: "Violation of PRIMARY KEY constraint".</summary>
    private const int DuplicatePrimaryKey = 2627;

    public static async Task<int> SaveAsync(DbContext db, Func<Task<int>> save)
    {
        try
        {
            return await save();
        }
        catch (DbUpdateException ex) when (ex.InnerException is SqlException { Number: DuplicatePrimaryKey })
        {
            db.ChangeTracker.Clear();
            throw new AlreadySavedException(ex);
        }
    }
}
