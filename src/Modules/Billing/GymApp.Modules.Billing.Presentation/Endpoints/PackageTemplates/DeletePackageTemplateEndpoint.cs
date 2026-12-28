using GymApp.Common.Presentation;
using GymApp.Modules.Billing.Application.Commands.PackageTemplates;
using MediatR;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;

namespace GymApp.Modules.Billing.Presentation.Endpoints.PackageTemplates;

internal sealed class DeletePackageTemplateEndpoint : IEndpoint
{
    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        app.MapDelete("api/v1/billing/package-templates/{templateId:guid}", async (
            Guid templateId, HttpContext http, ISender sender) =>
        {
            if (GymContext.Resolve(http) is not { } gymId)
                return GymContext.Required();

            var result = await sender.Send(new DeletePackageTemplateCommand(gymId, templateId));
            return result.IsSuccess ? Results.NoContent() : ApiResults.Problem(result.Error);
        })
        .RequireAuthorization("gym_staff")
        .WithSummary("Delete a package nobody bought")
        .WithDescription("For a package added by mistake. 409 when it was sold to someone: hide it instead (PUT with isActive=false).")
        .WithTags("Billing")
        .Produces(StatusCodes.Status204NoContent)
        .Produces<ApiResponse<object>>(StatusCodes.Status404NotFound)
        .Produces<ApiResponse<object>>(StatusCodes.Status409Conflict);
    }
}
