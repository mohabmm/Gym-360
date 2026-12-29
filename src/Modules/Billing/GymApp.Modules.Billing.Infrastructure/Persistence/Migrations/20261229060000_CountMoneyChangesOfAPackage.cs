using GymApp.Modules.Billing.Infrastructure.Data;
using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace GymApp.Modules.Billing.Infrastructure.Persistence.Migrations
{
    /// <summary>Two people writing money for one package at the same moment: the second one looks again.</summary>
    [DbContext(typeof(BillingDbContext))]
    [Migration("20261229060000_CountMoneyChangesOfAPackage")]
    public partial class CountMoneyChangesOfAPackage : Migration
    {
        /// <inheritdoc />
        // Idempotent: in Hard tenancy the startup schema patch (PtSchemaPatch) also adds it.
        protected override void Up(MigrationBuilder migrationBuilder) => migrationBuilder.Sql(@"
IF COL_LENGTH('billing.session_packages', 'MoneyChanges') IS NULL
    ALTER TABLE [billing].[session_packages] ADD [MoneyChanges] int NOT NULL CONSTRAINT [DF_session_packages_MoneyChanges] DEFAULT 0;");

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder) =>
            migrationBuilder.DropColumn(name: "MoneyChanges", schema: "billing", table: "session_packages");
    }
}
