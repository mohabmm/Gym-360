namespace GymApp.Common.Infrastructure.Tenancy.Provisioning;

/// <summary>
/// Schema-agnostic, idempotent T-SQL for every existing gym schema (they are created from the EF
/// model and never migrated):
/// <list type="bullet">
/// <item><c>announcements.NotifiedAt</c>: when people were told. What is already out is marked as
/// told, so showing an old announcement again does not send it to the whole gym.</item>
/// <item><c>session_member_logs</c>: Rating and Satisfaction may be empty, for a member who only
/// said how hard the session felt.</item>
/// </list>
/// </summary>
public static class NoticesAndFeelSchemaPatch
{
    // The UPDATE names a column its own batch adds, so it runs in a batch of its own.
    public const string Sql = @"
SET QUOTED_IDENTIFIER ON;
DECLARE @patch nvarchar(max) = N'';
SELECT @patch = @patch + N'
ALTER TABLE ' + QUOTENAME(s.name) + N'.announcements ADD [NotifiedAt] datetime2 NULL;
EXEC(N''UPDATE ' + QUOTENAME(s.name) + N'.announcements SET [NotifiedAt] = [PublishedAt] WHERE [PublishedAt] IS NOT NULL;'');'
FROM sys.schemas s
WHERE OBJECT_ID(s.name + N'.announcements', 'U') IS NOT NULL
  AND COL_LENGTH(s.name + N'.announcements', 'NotifiedAt') IS NULL;
SELECT @patch = @patch + N'
ALTER TABLE ' + QUOTENAME(s.name) + N'.session_member_logs ALTER COLUMN ' + QUOTENAME(c.name) + N' int NULL;'
FROM sys.schemas s
JOIN sys.columns c ON c.object_id = OBJECT_ID(s.name + N'.session_member_logs', 'U')
WHERE c.name IN (N'Rating', N'Satisfaction') AND c.is_nullable = 0;
IF LEN(@patch) > 0 EXEC sp_executesql @patch;";
}
