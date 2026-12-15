using GymApp.Common.Presentation;
using GymApp.Modules.Billing.Application.Commands.PackageTemplates;
using MediatR;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;

namespace GymApp.Modules.Billing.Presentation.Endpoints.PackageTemplates;

internal sealed class CreatePackageTemplateEndpoint : IEndpoint
{
    internal sealed record CreatePackageTemplateRequest(
        Guid GymId,
        string Name,
        int SessionCount,
        decimal PricePerSession,
        int? ValidityDays,
        decimal? TotalPrice = null);

    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        app.MapPost("api/v1/billing/package-templates", async (
            CreatePackageTemplateRequest request,
            HttpContext httpContext,
            ISender sender) =>
        {
            // The token's gym wins; a body gymId that names another gym is refused.
            var tokenGym = UserContext.TryGetGymId(httpContext);
            if (NamesAnotherGym(tokenGym, request.GymId))
                return ApiResults.Problem("FORBIDDEN_GYM", "You can only manage packages of your own gym.", StatusCodes.Status403Forbidden);
            var gymId = tokenGym ?? request.GymId;
            if (gymId == Guid.Empty)
                return GymContext.Required();

            var command = new CreatePackageTemplateCommand(
                gymId,
                request.Name,
                request.SessionCount,
                request.PricePerSession,
                request.ValidityDays,
                request.TotalPrice);

            var result = await sender.Send(command);

            return result.IsSuccess
                ? ApiResults.Created(result.Value, $"api/v1/billing/package-templates/{result.Value}")
                : ApiResults.Problem(result.Error);
        })
        .RequireAuthorization("gym_staff")
        .WithSummary("Create a session package template")
        .WithDescription("Creates a reusable session package template for a gym, defining session count and per-session price.")
        .WithTags("Billing")
        .Produces<ApiResponse<Guid>>(201)
        .Produces<ApiResponse<object>>(400)
        .Produces<ApiResponse<object>>(401)
        .Produces<ApiResponse<object>>(403);
    }

    /// <summary>The body names a gym, and it isn't the caller's own (token) gym.</summary>
    private static bool NamesAnotherGym(Guid? tokenGym, Guid bodyGym) =>
        tokenGym is { } own && bodyGym != Guid.Empty && bodyGym != own;
}
