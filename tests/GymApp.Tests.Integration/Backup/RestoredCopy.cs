namespace GymApp.Tests.Integration.Backup;

/// <summary>The restore of docs/BACKUPS.md: next to the original, under another name, never over it.</summary>
internal static class RestoredCopy
{
    public static string Sql(string file, string from, string to) => $"""
        DECLARE @move nvarchar(max) = (
            SELECT STRING_AGG(CONVERT(nvarchar(max), N', MOVE ''' + name + N''' TO ''/var/opt/mssql/data/{to}_' + CONVERT(nvarchar(9), file_id) + N''''), N'')
            FROM sys.master_files WHERE database_id = DB_ID(N'{from}'));
        EXEC (N'RESTORE DATABASE [{to}] FROM DISK = ''{file}'' WITH CHECKSUM' + @move);
        """;
}
