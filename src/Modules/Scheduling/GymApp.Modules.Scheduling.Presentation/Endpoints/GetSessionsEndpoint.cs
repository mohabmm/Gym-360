using GymApp.Common.Presentation;
using GymApp.Common.Domain;
using GymApp.Modules.Scheduling.Application.DTOs;
using GymApp.Modules.Scheduling.Application.Queries.GetCoachSessionScope;
using GymApp.Modules.Scheduling.Application.Queries.GetSessions;
using GymApp.Modules.Scheduling.Domain.Errors;
using MediatR;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Modules.Scheduling.Presentation.Endpoints;

internal sealed class GetSessionsEndpoint : IEndpoint
{
    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        app.MapGet("api/v1/scheduling/sessions", async (
            [FromHeader(Name = "X-Gym-Id")] Guid? headerGymId,
            [FromQuery(Name = "gymId")] Guid? queryGymId,
            Guid? trainerId,
            Guid? memberId,
            DateOnly? from,
            DateOnly? to,
            string? status,
            int page,
            int pageSize,
            string? memberConfirmation,
            HttpContext httpContext,
            ISender sender) =>
        {
            var resolved = headerGymId ?? queryGymId;
            if (resolved is null || resolved == Guid.Empty)
                return ApiResults.Problem(
                    "GYM_CONTEXT_REQUIRED",
                    "The X-Gym-Id header (or gymId query parameter) is required.",
                    400);

            var scope = await ScopeForCallerAsync(httpContext, resolved.Value, new SessionListScope(trainerId, memberId));
            if (scope.IsFailure)
                return ApiResults.Problem(scope.Error);

            var query = new GetSessionsQuery(
                resolved.Value, scope.Value.TrainerId, scope.Value.MemberId, from, to, status, page, pageSize, memberConfirmation);

            var result = await sender.Send(query);

            return result.IsSuccess
                ? ApiResults.Ok(result.Value)
                : ApiResults.Problem(result.Error);
        })
        .WithTags("Scheduling")
        .WithSummary("Get sessions list")
        .WithDescription("Returns a paginated list of sessions for a gym, filterable by trainer, member, date range, and status. A coach gets their own sessions, or (memberId alone) the sessions of one of their own clients; 403 for another coach's member.")
        .Produces<ApiResponse<PagedResponse<SessionDto>>>(StatusCodes.Status200OK)
        .Produces<ApiResponse<object>>(StatusCodes.Status401Unauthorized)
        .Produces<ApiResponse<object>>(StatusCodes.Status403Forbidden)
        .RequireAuthorization();
    }

    /// <summary>
    /// A coach lists their own sessions, or the sessions of one of their own clients; the filters
    /// they asked for are narrowed to that (403 for another coach's member). Every other caller
    /// keeps the filters as asked.
    /// </summary>
    private static async Task<Result<SessionListScope>> ScopeForCallerAsync(
        HttpContext httpContext, Guid gymId, SessionListScope asked)
    {
        if (!IsCoachOnly(httpContext))
            return Result.Success(asked);

        if (!UserContext.TryGetUserId(httpContext, out var coachId))
            return Result.Failure<SessionListScope>(SchedulingErrors.MemberNotYourClient);

        var sender = httpContext.RequestServices.GetRequiredService<ISender>();
        return await sender.Send(new GetCoachSessionScopeQuery(coachId, gymId, asked), httpContext.RequestAborted);
    }

    private static bool IsCoachOnly(HttpContext httpContext) =>
        string.Equals(UserContext.GetRole(httpContext), "trainer", StringComparison.OrdinalIgnoreCase)
        && !SessionAccess.IsStaffOrAdmin(httpContext.User);
}
