using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace GymApp.Modules.Scheduling.Infrastructure.Persistence.Migrations
{
    /// <inheritdoc />
    public partial class AddSessionVoiceNotes : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            // Idempotent: in Hard tenancy the startup schema patch (SessionVoiceNotesSchemaPatch) also
            // creates this table in every g{N}_scheduling schema.
            migrationBuilder.Sql(@"
IF OBJECT_ID('scheduling.session_voice_notes', 'U') IS NULL
BEGIN
    CREATE TABLE [scheduling].[session_voice_notes] (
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
        CONSTRAINT [PK_session_voice_notes] PRIMARY KEY ([Id]),
        CONSTRAINT [FK_session_voice_notes_sessions_SessionId] FOREIGN KEY ([SessionId])
            REFERENCES [scheduling].[sessions] ([Id]) ON DELETE CASCADE
    );
    CREATE UNIQUE INDEX [IX_session_voice_notes_SessionId] ON [scheduling].[session_voice_notes] ([SessionId]);
    CREATE INDEX [IX_session_voice_notes_MemberId] ON [scheduling].[session_voice_notes] ([MemberId]);
END;");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "session_voice_notes",
                schema: "scheduling");
        }
    }
}
