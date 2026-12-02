using GymApp.Common.Presentation;
using GymApp.Modules.Billing.Application.DTOs;
using GymApp.Modules.Billing.Application.Queries.PackageTemplates;
using MediatR;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Routing;

namespace GymApp.Modules.Billing.Presentation.Endpoints.PackageTemplates;

internal sealed class GetPackageTemplatesEndpoint : IEndpoint
{
    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        app.MapGet("api/v1/billing/package-templates", async (
            [FromHeader(Name = "X-Gym-Id")] Guid? headerGymId,
            [FromQuery(Name = "gymId")] Guid? queryGymId,
            [FromQuery(Name = "includeInactive")] bool? includeInactive,
            HttpContext httpContext,
            ISender sender) =>
        {
            var resolved = headerGymId ?? queryGymId;
            if (resolved is null || resolved == Guid.Empty)
                return ApiResults.Problem(
                    "GYM_CONTEXT_REQUIRED",
                    "The X-Gym-Id header (or gymId query parameter) is required.",
                    400);

            // Hidden packages are for the gym's staff managing them; members only ever see active ones.
            var isStaff = httpContext.User.HasClaim(c => c.Type == "staffRole");
            var query = new GetPackageTemplatesQuery(resolved.Value, includeInactive == true && isStaff);
            var result = await sender.Send(query);

            return result.IsSuccess
                ? ApiResults.Ok(result.Value)
                : ApiResults.Problem(result.Error);
        })
        .RequireAuthorization()
        .WithSummary("Get session package templates")
        .WithDescription("Returns the gym's active session package templates (fewest sessions first). Staff may pass includeInactive=true to also see hidden ones.")
        .WithTags("Billing")
        .Produces<ApiResponse<List<PackageTemplateDto>>>(200)
        .Produces<ApiResponse<object>>(401);
    }
}
