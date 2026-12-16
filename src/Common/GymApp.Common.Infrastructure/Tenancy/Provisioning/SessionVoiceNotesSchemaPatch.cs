namespace GymApp.Common.Infrastructure.Tenancy.Provisioning;

/// <summary>
/// Schema-agnostic, idempotent T-SQL for pt.voice_session_log in every schema that has
/// <c>session_exercise_logs</c> (legacy <c>scheduling</c> and per-gym <c>g{N}_scheduling</c>):
/// creates the <c>session_voice_notes</c> table. Per-gym tables are created from the EF model and
/// never migrated, so existing gyms need this on deploy. Mirrors SessionVoiceNoteConfiguration.
/// Adds only; never alters or drops data.
/// </summary>
public static class SessionVoiceNotesSchemaPatch
{
    public const string Sql = @"
SET QUOTED_IDENTIFIER ON;
DECLARE @patch nvarchar(max) = N'';
SELECT @patch = @patch + N'
IF OBJECT_ID(' + QUOTENAME(s.name + N'.session_voice_notes', '''') + N', ''U'') IS NULL
BEGIN
    CREATE TABLE ' + QUOTENAME(s.name) + N'.[session_voice_notes] (
        [Id]                uniqueidentifier NOT NULL,
        [SessionId]         uniqueidentifier NOT NULL,
        [GymId]             uniqueidentifier NOT NULL,
        [TrainerId]         uniqueidentifier NOT NULL,
        [MemberId]          uniqueidentifier NOT NULL,
        [StorageKey]        nvarchar(200)    NOT NULL,
        [ContentType]       nvarchar(50)     NOT NULL,
        [DurationSeconds]   int              NOT NULL,
        [Transcript]        nvarchar(4000)   NULL,
        [TranscriptStatus]  nvarchar(20)     NOT NULL,
        [TranscriptEdited]  bit              NOT NULL,
        [CreatedAt]         datetime2        NOT NULL,
        [UpdatedAt]         datetime2        NULL,
        CONSTRAINT ' + QUOTENAME(N'PK_' + s.name + N'_session_voice_notes') + N' PRIMARY KEY ([Id]),
        CONSTRAINT ' + QUOTENAME(N'FK_' + s.name + N'_session_voice_notes_sessions') + N' FOREIGN KEY ([SessionId])
            REFERENCES ' + QUOTENAME(s.name) + N'.[sessions] ([Id]) ON DELETE CASCADE
    );
    CREATE UNIQUE INDEX [IX_session_voice_notes_SessionId] ON ' + QUOTENAME(s.name) + N'.[session_voice_notes] ([SessionId]);
    CREATE INDEX [IX_session_voice_notes_MemberId] ON ' + QUOTENAME(s.name) + N'.[session_voice_notes] ([MemberId]);
END;'
FROM sys.schemas s
WHERE OBJECT_ID(s.name + N'.session_exercise_logs', 'U') IS NOT NULL
  AND OBJECT_ID(s.name + N'.sessions', 'U') IS NOT NULL;
IF LEN(@patch) > 0 EXEC sp_executesql @patch;";
}
