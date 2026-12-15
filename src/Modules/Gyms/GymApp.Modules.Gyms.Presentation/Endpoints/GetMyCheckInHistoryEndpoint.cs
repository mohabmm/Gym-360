using GymApp.Common.Presentation;
using GymApp.Modules.Gyms.Application.DTOs;
using GymApp.Modules.Gyms.Application.Queries.GetCheckInHistory;
using MediatR;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;

namespace GymApp.Modules.Gyms.Presentation.Endpoints;

/// <summary>
/// The signed-in member's own check-ins at a gym. The member app uses this
/// instead of the gym-wide list, which belongs to staff.
/// </summary>
internal sealed class GetMyCheckInHistoryEndpoint : IEndpoint
{
    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        app.MapGet("api/v1/gyms/{gymId:guid}/check-ins/me", async (
            Guid gymId,
            DateTime? from,
            DateTime? to,
            int? page,
            int? pageSize,
            HttpContext httpContext,
            ISender sender) =>
        {
            if (!CallerContext.TryGetUserId(httpContext, out var userId))
                return Results.Unauthorized();

            var query = new GetCheckInHistoryQuery(
                gymId, from, to, page ?? 1, pageSize ?? 20, MemberId: userId);

            var result = await sender.Send(query);

            return result.IsSuccess
                ? ApiResults.Ok(result.Value)
                : ApiResults.Problem(result.Error);
        })
        .WithTags("Gyms")
        .WithSummary("Get my check-in history")
        .WithDescription("Returns a paginated list of the signed-in member's own check-ins at the gym.")
        .Produces<ApiResponse<PagedResponse<CheckInDto>>>(200)
        .Produces<ApiResponse<object>>(401)
        .RequireAuthorization();
    }
}
