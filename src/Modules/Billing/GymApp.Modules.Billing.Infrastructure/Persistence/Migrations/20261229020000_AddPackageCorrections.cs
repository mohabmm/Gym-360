using GymApp.Modules.Billing.Infrastructure.Data;
using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace GymApp.Modules.Billing.Infrastructure.Persistence.Migrations
{
    /// <summary>What was left of a package cancelled, or its price put right, by the desk.</summary>
    [DbContext(typeof(BillingDbContext))]
    [Migration("20261229020000_AddPackageCorrections")]
    public partial class AddPackageCorrections : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            // Idempotent: in Hard tenancy the startup schema patch (PtSchemaPatch) also adds
            // these columns to every g{N}_billing table.
            migrationBuilder.Sql(@"
IF COL_LENGTH('billing.session_packages', 'CancelledSessions') IS NULL
    ALTER TABLE [billing].[session_packages] ADD [CancelledSessions] int NOT NULL CONSTRAINT [DF_session_packages_CancelledSessions] DEFAULT 0;
IF COL_LENGTH('billing.session_packages', 'CancelledAt') IS NULL
    ALTER TABLE [billing].[session_packages] ADD [CancelledAt] datetime2 NULL;
IF COL_LENGTH('billing.session_packages', 'CancelledBy') IS NULL
    ALTER TABLE [billing].[session_packages] ADD [CancelledBy] uniqueidentifier NULL;
IF COL_LENGTH('billing.session_packages', 'CancelReason') IS NULL
    ALTER TABLE [billing].[session_packages] ADD [CancelReason] nvarchar(500) NULL;
IF COL_LENGTH('billing.session_packages', 'PriceBefore') IS NULL
    ALTER TABLE [billing].[session_packages] ADD [PriceBefore] decimal(10,2) NULL;
IF COL_LENGTH('billing.session_packages', 'PriceCorrectedAt') IS NULL
    ALTER TABLE [billing].[session_packages] ADD [PriceCorrectedAt] datetime2 NULL;
IF COL_LENGTH('billing.session_packages', 'PriceCorrectedBy') IS NULL
    ALTER TABLE [billing].[session_packages] ADD [PriceCorrectedBy] uniqueidentifier NULL;
IF COL_LENGTH('billing.session_packages', 'PriceCorrectionReason') IS NULL
    ALTER TABLE [billing].[session_packages] ADD [PriceCorrectionReason] nvarchar(500) NULL;");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            foreach (var column in new[]
                     {
                         "CancelledSessions", "CancelledAt", "CancelledBy", "CancelReason",
                         "PriceBefore", "PriceCorrectedAt", "PriceCorrectedBy", "PriceCorrectionReason",
                     })
                migrationBuilder.DropColumn(name: column, schema: "billing", table: "session_packages");
        }
    }
}
