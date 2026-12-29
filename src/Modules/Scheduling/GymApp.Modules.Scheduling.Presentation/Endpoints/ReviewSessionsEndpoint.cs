using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Presentation;
using GymApp.Common.Presentation.FeatureFlags;
using GymApp.Modules.Scheduling.Application.Commands.RejectSessionDispute;
using GymApp.Modules.Scheduling.Application.Commands.ReverseSession;
using GymApp.Modules.Scheduling.Application.DTOs;
using GymApp.Modules.Scheduling.Application.Queries.GetSessionsForReview;
using MediatR;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.ModelBinding;

namespace GymApp.Modules.Scheduling.Presentation.Endpoints;

/// <summary>pt.dual_session_logging — desk reviews disputed sessions: reverses them, or closes the dispute when the session did happen.</summary>
internal sealed class ReviewSessionsEndpoint : IEndpoint
{
    /// <param name="Reason">Why the desk takes it back. Needed for a session the trainee did not dispute.</param>
    internal sealed record ReverseRequest(string? Reason);

    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        app.MapGet("api/v1/scheduling/sessions/review", async (
            [FromQuery] string? memberConfirmation,
            [FromHeader(Name = "X-Gym-Id")] Guid? headerGymId,
            HttpContext httpContext,
            ISender sender) =>
        {
            var gymId = UserContext.TryGetGymId(httpContext);
            if (gymId is null || gymId == Guid.Empty)
                return ApiResults.Problem("GYM_CONTEXT_REQUIRED", "Select a gym first (/api/v1/identity/select-gym).", 400);

            var result = await sender.Send(new GetSessionsForReviewQuery(gymId.Value, memberConfirmation));
            return result.IsSuccess ? ApiResults.Ok(result.Value) : ApiResults.Problem(result.Error);
        })
        .RequireAuthorization("gym_staff")
        .RequireFeature(FeatureKeys.PtDualSessionLogging)
        .WithTags("Scheduling")
        .WithSummary("Sessions waiting for desk review (default: disputed by the trainee)")
        .Produces<ApiResponse<IReadOnlyList<SessionDto>>>(StatusCodes.Status200OK);

        app.MapPost("api/v1/scheduling/sessions/{sessionId:guid}/reverse", (
            Guid sessionId,
            [FromHeader(Name = "X-Gym-Id")] Guid? headerGymId,
            [FromBody(EmptyBodyBehavior = EmptyBodyBehavior.Allow)] ReverseRequest? body,
            HttpContext httpContext,
            ISender sender) =>
            DecideAsync(httpContext, sender, gymId => new ReverseSessionCommand(sessionId, gymId, body?.Reason, StaffOf(httpContext))))
        .RequireAuthorization("gym_staff")
        .RequireFeature(FeatureKeys.PtDualSessionLogging)
        .RequireMayCorrect()
        .WithTags("Scheduling")
        .WithSummary("Take a session back (gives the package session back)")
        .WithDescription("A session the trainee disputed needs no reason. Any other recorded session, confirmed ones included, is taken back with a written reason; without one it answers Scheduling.SessionNotDisputed. The member and the coach are told.")
        .Produces(StatusCodes.Status204NoContent)
        .Produces<ApiResponse<object>>(StatusCodes.Status400BadRequest);

        app.MapPost("api/v1/scheduling/sessions/{sessionId:guid}/dispute/reject", (
            Guid sessionId,
            [FromHeader(Name = "X-Gym-Id")] Guid? headerGymId,
            HttpContext httpContext,
            ISender sender) =>
            DecideAsync(httpContext, sender, gymId => new RejectSessionDisputeCommand(sessionId, gymId)))
        .RequireAuthorization("gym_staff")
        .RequireFeature(FeatureKeys.PtDualSessionLogging)
        .WithTags("Scheduling")
        .WithSummary("Close a dispute: the session did happen")
        .WithDescription("The desk checked a session the trainee disputed and it did happen. The session becomes confirmed, the package session stays deducted and the session leaves the review list. A session that is not disputed answers with the same error as reverse.")
        .Produces(StatusCodes.Status204NoContent)
        .Produces<ApiResponse<object>>(StatusCodes.Status400BadRequest);
    }

    private static Guid? StaffOf(HttpContext httpContext) =>
        UserContext.TryGetUserId(httpContext, out var staffId) ? staffId : null;

    /// <summary>Runs the desk's decision on a disputed session in the gym the staff member selected.</summary>
    private static async Task<IResult> DecideAsync(HttpContext httpContext, ISender sender, Func<Guid, ICommand> decision)
    {
        var gymId = UserContext.TryGetGymId(httpContext);
        if (gymId is null || gymId == Guid.Empty)
            return ApiResults.Problem("GYM_CONTEXT_REQUIRED", "Select a gym first (/api/v1/identity/select-gym).", 400);

        var result = await sender.Send(decision(gymId.Value));
        return result.IsSuccess ? Results.NoContent() : ApiResults.Problem(result.Error);
    }
}
