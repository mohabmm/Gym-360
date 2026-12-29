namespace GymApp.Common.Infrastructure.Tenancy.Provisioning;

/// <summary>
/// Schema-agnostic, idempotent T-SQL for the diet tables of every existing gym (they are created from
/// the EF model and never migrated):
/// <list type="bullet">
/// <item><c>meal_plans.StoppedAt</c>: when a diet given by mistake was stopped. Every diet read names
/// the column, so without it a gym already open loses all its diet pages.</item>
/// <item><c>food_logs</c>: one food day per person and gym. Only the shared legacy schema still has the
/// older rule, one per person and day in all gyms together.</item>
/// </list>
/// </summary>
public static class DietTablesSchemaPatch
{
    public const string Sql = @"
SET QUOTED_IDENTIFIER ON;
DECLARE @patch nvarchar(max) = N'';
SELECT @patch = @patch + N'
ALTER TABLE ' + QUOTENAME(s.name) + N'.meal_plans ADD [StoppedAt] datetime2 NULL;'
FROM sys.schemas s
WHERE OBJECT_ID(s.name + N'.meal_plans', 'U') IS NOT NULL
  AND COL_LENGTH(s.name + N'.meal_plans', 'StoppedAt') IS NULL;
SELECT @patch = @patch + N'
DROP INDEX IF EXISTS [IX_food_logs_user_date] ON ' + QUOTENAME(s.name) + N'.food_logs;
DROP INDEX IF EXISTS [IX_food_logs_user_gym] ON ' + QUOTENAME(s.name) + N'.food_logs;
CREATE UNIQUE INDEX [IX_food_logs_user_gym_date] ON ' + QUOTENAME(s.name) + N'.food_logs ([UserId], [GymId], [Date]);'
FROM sys.schemas s
WHERE OBJECT_ID(s.name + N'.food_logs', 'U') IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM sys.indexes i
                  WHERE i.object_id = OBJECT_ID(s.name + N'.food_logs', 'U') AND i.name = N'IX_food_logs_user_gym_date');
IF LEN(@patch) > 0 EXEC sp_executesql @patch;";
}
