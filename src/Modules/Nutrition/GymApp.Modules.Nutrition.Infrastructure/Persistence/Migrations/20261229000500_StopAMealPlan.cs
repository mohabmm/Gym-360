using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace GymApp.Modules.Nutrition.Infrastructure.Persistence.Migrations
{
    /// <inheritdoc />
    public partial class StopAMealPlan : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<DateTime>(
                name: "StoppedAt",
                schema: "nutrition",
                table: "meal_plans",
                type: "datetime2",
                nullable: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "StoppedAt",
                schema: "nutrition",
                table: "meal_plans");
        }
    }
}
