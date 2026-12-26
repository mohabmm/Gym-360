using GymApp.Common.Presentation;
using GymApp.Modules.Scheduling.Application.DTOs;
using GymApp.Modules.Scheduling.Application.Queries.GetSessionStats;
using MediatR;
using Microsoft.AspNetCore.Http;

namespace GymApp.Modules.Scheduling.Presentation.Endpoints;

internal sealed class GetSessionStatsEndpoint : IEndpoint
{
    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        app.MapGet("api/v1/scheduling/sessions/stats", async (
            Guid trainerId,
            Guid gymId,
            DateOnly? from,
            DateOnly? to,
            HttpContext httpContext,
            ISender sender) =>
        {
            // Gym staff see any coach's numbers; a coach sees only their own. This used to answer
            // any signed-in user, so a member could read any coach's session counts.
            if (!CanSeeStats(httpContext, trainerId))
                return ApiResults.Problem("FORBIDDEN", "You can only see your own session statistics.", 403);

            var query = new GetSessionStatsQuery(trainerId, gymId, from, to);

            var result = await sender.Send(query);

            return result.IsSuccess
                ? ApiResults.Ok(result.Value)
                : ApiResults.Problem(result.Error);
        })
        .WithTags("Scheduling")
        .WithSummary("Get session statistics")
        .WithDescription("Returns aggregated session statistics for a trainer including completed, cancelled, and no-show counts and the overall completion rate within an optional date range. Gym staff and platform admins see any trainer; a trainer sees only their own; others get 403.")
        .Produces<ApiResponse<SessionStatsResponse>>(StatusCodes.Status200OK)
        .Produces<ApiResponse<object>>(StatusCodes.Status401Unauthorized)
        .Produces<ApiResponse<object>>(StatusCodes.Status403Forbidden)
        .Produces<ApiResponse<object>>(StatusCodes.Status404NotFound)
        .RequireAuthorization();
    }

    private static bool CanSeeStats(HttpContext httpContext, Guid trainerId) =>
        SessionAccess.IsStaffOrAdmin(httpContext.User)
        || (UserContext.TryGetUserId(httpContext, out var callerId) && callerId == trainerId);
}
