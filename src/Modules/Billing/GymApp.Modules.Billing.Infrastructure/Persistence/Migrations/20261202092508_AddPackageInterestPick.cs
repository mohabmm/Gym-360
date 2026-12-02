using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace GymApp.Modules.Billing.Infrastructure.Persistence.Migrations
{
    /// <inheritdoc />
    public partial class AddPackageInterestPick : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            // Idempotent: in Hard tenancy the startup schema patch (PtSchemaPatch) also adds
            // these columns to every g{N}_billing.package_interests table.
            migrationBuilder.Sql(@"
IF COL_LENGTH('billing.package_interests', 'RequestedTemplateId') IS NULL
    ALTER TABLE [billing].[package_interests] ADD [RequestedTemplateId] uniqueidentifier NULL;
IF COL_LENGTH('billing.package_interests', 'RequestedSessions') IS NULL
    ALTER TABLE [billing].[package_interests] ADD [RequestedSessions] int NULL;
IF COL_LENGTH('billing.package_interests', 'RequestedPackageName') IS NULL
    ALTER TABLE [billing].[package_interests] ADD [RequestedPackageName] nvarchar(100) NULL;");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "RequestedPackageName",
                schema: "billing",
                table: "package_interests");

            migrationBuilder.DropColumn(
                name: "RequestedSessions",
                schema: "billing",
                table: "package_interests");

            migrationBuilder.DropColumn(
                name: "RequestedTemplateId",
                schema: "billing",
                table: "package_interests");
        }
    }
}
