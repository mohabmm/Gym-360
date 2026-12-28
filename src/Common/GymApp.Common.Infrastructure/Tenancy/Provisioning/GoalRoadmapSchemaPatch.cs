namespace GymApp.Common.Infrastructure.Tenancy.Provisioning;

/// <summary>
/// Schema-agnostic, idempotent T-SQL that adds the pt.goal_roadmap columns (event type, date and
/// label; the coach's expected kg range) to <c>progress_goals</c> in every schema that has the
/// table (legacy <c>progress</c> and per-gym <c>g{N}_progress</c>). Per-gym tables are created from
/// the EF model and never migrated, so existing gyms need this on deploy. Mirrors
/// ProgressGoalConfiguration. Adds nullable columns only; never alters or drops data.
/// </summary>
public static class GoalRoadmapSchemaPatch
{
    public const string Sql = @"
SET QUOTED_IDENTIFIER ON;
DECLARE @patch nvarchar(max) = N'';
SELECT @patch = @patch + N'
IF COL_LENGTH(' + QUOTENAME(s.name + N'.progress_goals', '''') + N', ''EventType'') IS NULL
    ALTER TABLE ' + QUOTENAME(s.name) + N'.[progress_goals] ADD [EventType] nvarchar(20) NULL;
IF COL_LENGTH(' + QUOTENAME(s.name + N'.progress_goals', '''') + N', ''EventDate'') IS NULL
    ALTER TABLE ' + QUOTENAME(s.name) + N'.[progress_goals] ADD [EventDate] date NULL;
IF COL_LENGTH(' + QUOTENAME(s.name + N'.progress_goals', '''') + N', ''EventLabel'') IS NULL
    ALTER TABLE ' + QUOTENAME(s.name) + N'.[progress_goals] ADD [EventLabel] nvarchar(40) NULL;
IF COL_LENGTH(' + QUOTENAME(s.name + N'.progress_goals', '''') + N', ''ExpectedMinKg'') IS NULL
    ALTER TABLE ' + QUOTENAME(s.name) + N'.[progress_goals] ADD [ExpectedMinKg] decimal(5,2) NULL;
IF COL_LENGTH(' + QUOTENAME(s.name + N'.progress_goals', '''') + N', ''ExpectedMaxKg'') IS NULL
    ALTER TABLE ' + QUOTENAME(s.name) + N'.[progress_goals] ADD [ExpectedMaxKg] decimal(5,2) NULL;
IF COL_LENGTH(' + QUOTENAME(s.name + N'.progress_goals', '''') + N', ''ExpectedSetBy'') IS NULL
    ALTER TABLE ' + QUOTENAME(s.name) + N'.[progress_goals] ADD [ExpectedSetBy] uniqueidentifier NULL;'
FROM sys.schemas s
WHERE OBJECT_ID(s.name + N'.progress_goals', 'U') IS NOT NULL;
IF LEN(@patch) > 0 EXEC sp_executesql @patch;";

    /// <summary>
    /// What the coach's range was given for (goal, date, day). A range given before these columns
    /// existed is taken to be for the goal as it stands when the coach was the last to change it;
    /// when the member changed it afterwards nobody knows, and the columns stay empty.
    /// </summary>
    public const string EstimateSql = @"
SET QUOTED_IDENTIFIER ON;
DECLARE @columns nvarchar(max) = N'', @fill nvarchar(max) = N'';
SELECT @columns = @columns + N'
ALTER TABLE ' + QUOTENAME(s.name) + N'.[progress_goals] ADD [ExpectedForGoal] nvarchar(20) NULL, [ExpectedForDate] date NULL, [ExpectedSetAt] datetime2 NULL;',
    @fill = @fill + N'
UPDATE ' + QUOTENAME(s.name) + N'.[progress_goals]
SET [ExpectedForGoal] = [Goal], [ExpectedForDate] = [EventDate], [ExpectedSetAt] = [UpdatedAt]
WHERE [ExpectedMinKg] IS NOT NULL AND [SetBy] = [ExpectedSetBy];'
FROM sys.schemas s
WHERE OBJECT_ID(s.name + N'.progress_goals', 'U') IS NOT NULL
  AND COL_LENGTH(QUOTENAME(s.name) + N'.progress_goals', 'ExpectedForGoal') IS NULL;
IF LEN(@columns) > 0
BEGIN
    EXEC sp_executesql @columns;
    EXEC sp_executesql @fill;
END";
}
