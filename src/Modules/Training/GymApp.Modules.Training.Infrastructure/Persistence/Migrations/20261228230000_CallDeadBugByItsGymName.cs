using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace GymApp.Modules.Training.Infrastructure.Persistence.Migrations
{
    /// <inheritdoc />
    public partial class CallDeadBugByItsGymName : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder) => Rename(migrationBuilder, "ديد باج");

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder) => Rename(migrationBuilder, "تمرين الحشرة الميتة");

        private static void Rename(MigrationBuilder migrationBuilder, string name) => migrationBuilder.UpdateData(
            schema: "training",
            table: "exercises",
            keyColumn: "Id",
            keyValue: new Guid("a1b2c36d-e5f6-7890-abcd-ef1234567890"),
            column: "NameAr",
            value: name);
    }
}
