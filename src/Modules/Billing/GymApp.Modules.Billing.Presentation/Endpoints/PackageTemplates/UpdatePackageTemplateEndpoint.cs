using GymApp.Common.Presentation;
using GymApp.Modules.Billing.Application.Commands.PackageTemplates;
using MediatR;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;

namespace GymApp.Modules.Billing.Presentation.Endpoints.PackageTemplates;

internal sealed class UpdatePackageTemplateEndpoint : IEndpoint
{
    internal sealed record Request(
        string? Name,
        int? SessionCount,
        decimal? PricePerSession,
        bool? IsActive,
        int? ValidityDays,
        decimal? TotalPrice = null,
        bool ClearValidity = false);

    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        app.MapPut("api/v1/billing/package-templates/{id:guid}", async (
            Guid id,
            Request request,
            HttpContext httpContext,
            ISender sender) =>
        {
            var gymId = GymContext.Resolve(httpContext);
            if (gymId is null)
                return GymContext.Required();

            var command = new UpdatePackageTemplateCommand(
                id, gymId.Value, request.Name, request.SessionCount, request.PricePerSession, request.IsActive, request.ValidityDays, request.TotalPrice)
            {
                ClearValidity = request.ClearValidity,
            };
            var result = await sender.Send(command);
            return result.IsSuccess
                ? Results.Ok(new ApiResponse<object>(null))
                : ApiResults.Problem(result.Error);
        })
        .RequireAuthorization("gym_staff")
        .WithSummary("Update a session package template")
        .WithDescription("Fields left out keep their current value. clearValidity: true removes the 'valid for N days' limit (leaving validityDays out keeps it).")
        .WithTags("Billing")
        .Produces<ApiResponse<object>>(200)
        .Produces<ApiResponse<object>>(400)
        .Produces<ApiResponse<object>>(401)
        .Produces<ApiResponse<object>>(403)
        .Produces<ApiResponse<object>>(404);
    }
}
