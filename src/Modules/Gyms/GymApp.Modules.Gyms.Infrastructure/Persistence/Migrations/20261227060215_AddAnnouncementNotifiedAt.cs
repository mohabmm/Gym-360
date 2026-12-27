using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace GymApp.Modules.Gyms.Infrastructure.Persistence.Migrations
{
    /// <inheritdoc />
    public partial class AddAnnouncementNotifiedAt : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            // Idempotent, and in Hard tenancy the startup patch (NoticesAndFeelSchemaPatch) does the
            // same for every g{N}_gyms.announcements table. What is already out was never announced
            // to anyone; showing it again must not announce it now. The UPDATE names a column this
            // batch adds, so it runs in a batch of its own.
            migrationBuilder.Sql(@"
IF COL_LENGTH('gyms.announcements', 'NotifiedAt') IS NULL
BEGIN
    ALTER TABLE [gyms].[announcements] ADD [NotifiedAt] datetime2 NULL;
    EXEC(N'UPDATE [gyms].[announcements] SET [NotifiedAt] = [PublishedAt] WHERE [PublishedAt] IS NOT NULL;');
END");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "NotifiedAt",
                schema: "gyms",
                table: "announcements");
        }
    }
}
