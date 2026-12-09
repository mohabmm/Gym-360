using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace GymApp.Modules.Progress.Infrastructure.Persistence.Migrations
{
    /// <inheritdoc />
    public partial class AddGoalRoadmap : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            // Idempotent: the startup schema patch (GoalRoadmapSchemaPatch) runs first and may
            // already have added these columns to the legacy progress schema.
            migrationBuilder.Sql(@"
IF COL_LENGTH(N'progress.progress_goals', N'EventType') IS NULL
    ALTER TABLE [progress].[progress_goals] ADD [EventType] nvarchar(20) NULL;
IF COL_LENGTH(N'progress.progress_goals', N'EventDate') IS NULL
    ALTER TABLE [progress].[progress_goals] ADD [EventDate] date NULL;
IF COL_LENGTH(N'progress.progress_goals', N'EventLabel') IS NULL
    ALTER TABLE [progress].[progress_goals] ADD [EventLabel] nvarchar(40) NULL;
IF COL_LENGTH(N'progress.progress_goals', N'ExpectedMinKg') IS NULL
    ALTER TABLE [progress].[progress_goals] ADD [ExpectedMinKg] decimal(5,2) NULL;
IF COL_LENGTH(N'progress.progress_goals', N'ExpectedMaxKg') IS NULL
    ALTER TABLE [progress].[progress_goals] ADD [ExpectedMaxKg] decimal(5,2) NULL;
IF COL_LENGTH(N'progress.progress_goals', N'ExpectedSetBy') IS NULL
    ALTER TABLE [progress].[progress_goals] ADD [ExpectedSetBy] uniqueidentifier NULL;");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "EventDate",
                schema: "progress",
                table: "progress_goals");

            migrationBuilder.DropColumn(
                name: "EventLabel",
                schema: "progress",
                table: "progress_goals");

            migrationBuilder.DropColumn(
                name: "EventType",
                schema: "progress",
                table: "progress_goals");

            migrationBuilder.DropColumn(
                name: "ExpectedMaxKg",
                schema: "progress",
                table: "progress_goals");

            migrationBuilder.DropColumn(
                name: "ExpectedMinKg",
                schema: "progress",
                table: "progress_goals");

            migrationBuilder.DropColumn(
                name: "ExpectedSetBy",
                schema: "progress",
                table: "progress_goals");
        }
    }
}
