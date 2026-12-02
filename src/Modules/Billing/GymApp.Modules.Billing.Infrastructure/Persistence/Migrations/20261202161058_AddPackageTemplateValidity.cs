using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace GymApp.Modules.Billing.Infrastructure.Persistence.Migrations
{
    /// <inheritdoc />
    public partial class AddPackageTemplateValidity : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            // Idempotent: in Hard tenancy the startup schema patch (PtSchemaPatch) also adds
            // this column to every g{N}_billing.session_package_templates table.
            migrationBuilder.Sql(@"
IF COL_LENGTH('billing.session_package_templates', 'ValidityDays') IS NULL
    ALTER TABLE [billing].[session_package_templates] ADD [ValidityDays] int NULL;");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "ValidityDays",
                schema: "billing",
                table: "session_package_templates");
        }
    }
}
