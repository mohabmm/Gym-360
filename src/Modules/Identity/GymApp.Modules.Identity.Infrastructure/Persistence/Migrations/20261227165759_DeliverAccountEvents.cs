using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace GymApp.Modules.Identity.Infrastructure.Persistence.Migrations
{
    /// <inheritdoc />
    public partial class DeliverAccountEvents : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            // Idempotent: an earlier outbox backfill at startup may already have made this table.
            migrationBuilder.Sql(@"
IF OBJECT_ID('identity.outbox_message_consumers', 'U') IS NULL
    CREATE TABLE [identity].[outbox_message_consumers] (
        [OutboxMessageId] uniqueidentifier NOT NULL,
        [Name] nvarchar(200) NOT NULL,
        CONSTRAINT [PK_outbox_message_consumers] PRIMARY KEY ([OutboxMessageId], [Name])
    );");

            // Until now nothing read these events. Delivering months-old ones would put coaches who
            // have left back on a gym's list, and open gyms nobody asked for any more.
            migrationBuilder.Sql(@"
UPDATE [identity].[outbox_messages]
SET [ProcessedOnUtc] = SYSUTCDATETIME(), [Error] = N'Not delivered: written before account events were read.'
WHERE [ProcessedOnUtc] IS NULL;");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "outbox_message_consumers",
                schema: "identity");
        }
    }
}
