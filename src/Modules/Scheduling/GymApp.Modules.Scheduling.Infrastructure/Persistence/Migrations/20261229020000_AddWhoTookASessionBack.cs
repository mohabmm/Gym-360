using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace GymApp.Modules.Scheduling.Infrastructure.Persistence.Migrations
{
    /// <summary>Who took a session back: the coach, or somebody at the desk.</summary>
    [DbContext(typeof(SchedulingDbContext))]
    [Migration("20261229020000_AddWhoTookASessionBack")]
    public partial class AddWhoTookASessionBack : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            // Idempotent: in Hard tenancy the startup schema patch (PtSchemaPatch) also adds
            // this column to every g{N}_scheduling table.
            migrationBuilder.Sql(@"
IF COL_LENGTH('scheduling.sessions', 'TakenBackBy') IS NULL
    ALTER TABLE [scheduling].[sessions] ADD [TakenBackBy] uniqueidentifier NULL;");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(name: "TakenBackBy", schema: "scheduling", table: "sessions");
        }
    }
}
