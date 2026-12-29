using GymApp.Common.Infrastructure.Tenancy.Provisioning;
using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace GymApp.Modules.Progress.Infrastructure.Persistence.Migrations
{
    /// <summary>The goal and date the coach's expected change was given for, on the legacy schema.</summary>
    [DbContext(typeof(ProgressDbContext))]
    [Migration("20261228220000_AddWhatTheEstimateWasFor")]
    public partial class AddWhatTheEstimateWasFor : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            // The same idempotent patch existing gyms get at startup, which may have run already.
            migrationBuilder.Sql(GoalRoadmapSchemaPatch.EstimateSql);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            foreach (var column in new[] { "ExpectedForGoal", "ExpectedForDate", "ExpectedSetAt" })
                migrationBuilder.DropColumn(name: column, schema: "progress", table: "progress_goals");
        }
    }
}
