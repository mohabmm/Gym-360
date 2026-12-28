using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace GymApp.Modules.Billing.Infrastructure.Persistence.Migrations
{
    /// <inheritdoc />
    public partial class AddPackageMoneyAndHandover : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            // Idempotent: in Hard tenancy the startup schema patch (PtSchemaPatch) also adds
            // these columns to every g{N}_billing table.
            migrationBuilder.Sql(@"
IF COL_LENGTH('billing.session_packages', 'NotPaidYet') IS NULL
    ALTER TABLE [billing].[session_packages] ADD [NotPaidYet] bit NOT NULL DEFAULT CAST(0 AS bit);
IF COL_LENGTH('billing.session_packages', 'SoldByTrainerId') IS NULL
    ALTER TABLE [billing].[session_packages] ADD [SoldByTrainerId] uniqueidentifier NULL;
IF COL_LENGTH('billing.package_usage', 'TrainerId') IS NULL
    ALTER TABLE [billing].[package_usage] ADD [TrainerId] uniqueidentifier NULL;");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(name: "NotPaidYet", schema: "billing", table: "session_packages");
            migrationBuilder.DropColumn(name: "SoldByTrainerId", schema: "billing", table: "session_packages");
            migrationBuilder.DropColumn(name: "TrainerId", schema: "billing", table: "package_usage");
        }
    }
}
