using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace GymApp.Modules.Progress.Infrastructure.Persistence.Migrations
{
    /// <inheritdoc />
    public partial class AddSuccessStories : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            // Idempotent: the startup schema patch (SuccessStoriesSchemaPatch) runs first and may
            // already have added the column and table to the legacy progress schema.
            migrationBuilder.Sql(@"
IF COL_LENGTH(N'progress.progress_photos', N'StorageKey') IS NULL
    ALTER TABLE [progress].[progress_photos] ADD [StorageKey] nvarchar(120) NULL;
IF OBJECT_ID(N'progress.success_stories', N'U') IS NULL
BEGIN
    CREATE TABLE [progress].[success_stories] (
        [Id] uniqueidentifier NOT NULL,
        [UserId] uniqueidentifier NOT NULL,
        [GymId] uniqueidentifier NOT NULL,
        [TrainerId] uniqueidentifier NULL,
        [Goal] nvarchar(20) NULL,
        [BeforePhotoId] uniqueidentifier NOT NULL,
        [AfterPhotoId] uniqueidentifier NOT NULL,
        [Weeks] int NOT NULL,
        [WeightChangeKg] decimal(6,2) NULL,
        [DisplayName] nvarchar(40) NULL,
        [ConsentText] nvarchar(1000) NOT NULL,
        [ConsentGrantedAt] datetime2 NOT NULL,
        [Status] nvarchar(20) NOT NULL,
        [ModeratedBy] uniqueidentifier NULL,
        [ModeratedAt] datetime2 NULL,
        [WithdrawnAt] datetime2 NULL,
        [CreatedAt] datetime2 NOT NULL,
        CONSTRAINT [PK_success_stories] PRIMARY KEY ([Id])
    );
    CREATE INDEX [IX_success_stories_gym_status] ON [progress].[success_stories] ([GymId], [Status]);
    CREATE INDEX [IX_success_stories_user_gym] ON [progress].[success_stories] ([UserId], [GymId]);
END;");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "success_stories",
                schema: "progress");

            migrationBuilder.DropColumn(
                name: "StorageKey",
                schema: "progress",
                table: "progress_photos");
        }
    }
}
