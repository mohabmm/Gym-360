using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Presentation;
using GymApp.Common.Presentation.FeatureFlags;
using GymApp.Modules.Scheduling.Application.Commands.UndoSession;
using MediatR;

namespace GymApp.Modules.Scheduling.Presentation.Endpoints;

/// <summary>pt.dual_session_logging — the coach undoes a session he recorded by mistake.</summary>
internal sealed class UndoSessionEndpoint : IEndpoint
{
    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        app.MapPost("api/v1/scheduling/sessions/{sessionId:guid}/undo", async (
            Guid sessionId,
            ISender sender) =>
        {
            var result = await sender.Send(new UndoSessionCommand(sessionId));
            return result.IsSuccess ? Results.NoContent() : ApiResults.Problem(result.Error);
        })
        .RequireAuthorization("trainer")
        .RequireFeature(FeatureKeys.PtDualSessionLogging)
        .RequireSessionActor(SessionActor.Coach)
        .WithTags("Scheduling")
        .WithSummary("Undo a session recorded today")
        .WithDescription("The coach who recorded the session undoes it on the same day (Africa/Cairo): it stops counting, the package session is given back and the member is told. Later the desk takes it back (reverse).")
        .Produces(StatusCodes.Status204NoContent)
        .Produces<ApiResponse<object>>(StatusCodes.Status403Forbidden)
        .Produces<ApiResponse<object>>(StatusCodes.Status404NotFound)
        .Produces<ApiResponse<object>>(StatusCodes.Status409Conflict);
    }
}
