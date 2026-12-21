using GymApp.Common.Presentation;
using GymApp.Modules.Scheduling.Application.DTOs;
using GymApp.Modules.Scheduling.Application.Queries.GetUpcomingSessions;
using MediatR;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;

namespace GymApp.Modules.Scheduling.Presentation.Endpoints;

internal sealed class GetUpcomingSessionsEndpoint : IEndpoint
{
    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        app.MapGet("api/v1/scheduling/sessions/upcoming", async (
            HttpContext httpContext,
            [FromHeader(Name = "X-Gym-Id")] Guid? gymIdHeader,
            [FromQuery] Guid? gymId,
            [FromQuery] Guid? userId,
            [FromQuery] string? role,
            ISender sender) =>
        {
            if (!UserContext.TryGetUserId(httpContext, out var authenticatedUserId))
                return Results.Unauthorized();

            var resolvedGymId = ResolveGymId(httpContext, gymId, gymIdHeader);
            if (resolvedGymId is null)
                return ApiResults.Problem(
                    "GYM_CONTEXT_REQUIRED",
                    "The X-Gym-Id header (or gymId query parameter) is required.",
                    400);

            // Coaches and members see their own upcoming sessions; only staff may ask for someone else's.
            var subjectId = SessionAccess.IsStaffOrAdmin(httpContext.User)
                ? userId ?? authenticatedUserId
                : authenticatedUserId;

            var query = new GetUpcomingSessionsQuery(
                subjectId,
                resolvedGymId.Value,
                ResolveRole(httpContext, role));

            var result = await sender.Send(query);

            return result.IsSuccess
                ? ApiResults.Ok(result.Value)
                : ApiResults.Problem(result.Error);
        })
        .WithTags("Scheduling")
        .WithSummary("Get upcoming sessions")
        .WithDescription("Returns the next upcoming sessions for the authenticated user at the gym specified by X-Gym-Id (or gymId query parameter). Role is derived from the JWT; userId/role query parameters may override for admin tooling.")
        .Produces<ApiResponse<List<SessionDto>>>(StatusCodes.Status200OK)
        .Produces<ApiResponse<object>>(StatusCodes.Status400BadRequest)
        .Produces<ApiResponse<object>>(StatusCodes.Status401Unauthorized)
        .RequireAuthorization();
    }

    // Query string wins over the X-Gym-Id header, which wins over the JWT; an empty id counts as missing.
    private static Guid? ResolveGymId(HttpContext httpContext, Guid? queryGymId, Guid? headerGymId)
    {
        var gymId = queryGymId ?? headerGymId ?? UserContext.TryGetGymId(httpContext);
        return gymId == Guid.Empty ? null : gymId;
    }

    private static string ResolveRole(HttpContext httpContext, string? queryRole) =>
        queryRole ?? UserContext.GetRole(httpContext) ?? "trainee";
}
