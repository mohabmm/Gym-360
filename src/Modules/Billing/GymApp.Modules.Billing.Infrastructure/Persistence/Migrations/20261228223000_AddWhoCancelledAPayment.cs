using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace GymApp.Modules.Billing.Infrastructure.Persistence.Migrations
{
    /// <inheritdoc />
    public partial class AddWhoCancelledAPayment : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            // Idempotent: in Hard tenancy the startup schema patch (PtSchemaPatch) also adds
            // these columns to every g{N}_billing table.
            migrationBuilder.Sql(@"
IF COL_LENGTH('billing.payments', 'VoidedAt') IS NULL
    ALTER TABLE [billing].[payments] ADD [VoidedAt] datetime2 NULL;
IF COL_LENGTH('billing.payments', 'VoidedBy') IS NULL
    ALTER TABLE [billing].[payments] ADD [VoidedBy] uniqueidentifier NULL;");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(name: "VoidedAt", schema: "billing", table: "payments");
            migrationBuilder.DropColumn(name: "VoidedBy", schema: "billing", table: "payments");
        }
    }
}
