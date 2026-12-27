using GymApp.Api.Extensions;
using GymApp.Common.Application.Backup;
using GymApp.Common.Presentation;
using GymApp.Common.Presentation.FeatureFlags;

namespace GymApp.Api.Orchestration;

/// <summary>
/// Where a missing daily database copy shows. Not a registered health check on purpose:
/// /health/live runs all of those, and a late copy must never get the running app restarted.
/// </summary>
internal sealed class BackupStatusEndpoint : IEndpoint
{
    private const string Ok = "ok";
    private const string Late = "late";
    private const string Off = "off";

    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        // For an outside watcher: one word, 200 when all is well and 503 when not. No time, no path.
        app.MapGet("health/backup", async (IConfiguration configuration, DailyBackupRunner runner, CancellationToken ct) =>
        {
            var state = await StateAsync(configuration, runner, ct);
            return Results.Text(state, statusCode: state == Ok ? StatusCodes.Status200OK : StatusCodes.Status503ServiceUnavailable);
        })
        .ExcludeFromDescription()
        .AllowAnonymous()
        // Platform upkeep, not a gym feature.
        .AlwaysOn();

        app.MapGet("api/v1/admin/backup-status", async (
            IConfiguration configuration, DailyBackupRunner runner, IDatabaseBackup backup, CancellationToken ct) =>
            Results.Ok(new ApiResponse<object>(new
            {
                state = await StateAsync(configuration, runner, ct),
                lastGoodCopyAt = await backup.LastGoodCopyUtcAsync(ct),
            })))
        .WithTags("Admin", "Settings")
        .WithSummary("State of the daily database copy: ok, late or off")
        .RequireAuthorization("platform_admin");
    }

    private static async Task<string> StateAsync(IConfiguration configuration, DailyBackupRunner runner, CancellationToken ct)
    {
        if (!BackupExtensions.IsOn(configuration))
            return Off;
        return await runner.StateAsync(ct) == BackupState.Ok ? Ok : Late;
    }
}
