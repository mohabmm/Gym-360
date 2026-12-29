using Microsoft.Data.SqlClient;

namespace GymApp.Api.Middleware;

/// <summary>
/// Every gym has tables of its own. A page of a gym opened by somebody who is in none looks for tables
/// that belong to nobody: a question that cannot be answered, not a fault of the server.
/// </summary>
internal static class MissingGymTables
{
    /// <summary>SQL Server: "Invalid object name".</summary>
    private const int InvalidObjectName = 208;

    public static bool IsBehind(Exception exception)
    {
        for (var cause = exception; cause is not null; cause = cause.InnerException)
        {
            if (cause is SqlException { Number: InvalidObjectName })
                return true;
        }

        return false;
    }
}
