using GymApp.Common.Presentation;
using GymApp.Modules.Identity.Application.Queries.GetMyConsents;
using MediatR;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;

namespace GymApp.Modules.Identity.Presentation.Endpoints;

internal sealed class GetMyConsentsEndpoint : IEndpoint
{
    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        app.MapGet("api/v1/identity/consent", async (HttpContext httpContext, ISender sender) =>
        {
            if (!UserContext.TryGetUserId(httpContext, out var userId))
                return Results.Unauthorized();

            var result = await sender.Send(new GetMyConsentsQuery(userId));

            return result.IsSuccess
                ? Results.Ok(new ApiResponse<IReadOnlyList<UserConsentResponse>>(result.Value))
                : ApiResults.Problem(result.Error);
        })
        .WithTags("Identity", "PDPL")
        .WithSummary("List my consents (PDPL)")
        .WithDescription("Returns the authenticated user's current consent choices. User id is derived from the JWT.")
        .Produces<ApiResponse<IReadOnlyList<UserConsentResponse>>>(StatusCodes.Status200OK)
        .Produces<ApiResponse<object>>(StatusCodes.Status401Unauthorized)
        .RequireAuthorization();
    }
}
