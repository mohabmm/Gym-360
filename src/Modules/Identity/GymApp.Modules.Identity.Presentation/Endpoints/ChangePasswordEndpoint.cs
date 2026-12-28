using GymApp.Common.Presentation;
using GymApp.Modules.Identity.Application.Commands.ChangePassword;
using MediatR;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;

namespace GymApp.Modules.Identity.Presentation.Endpoints;

internal sealed class ChangePasswordEndpoint : IEndpoint
{
    internal sealed record Request(string CurrentPassword, string NewPassword, string? RefreshToken);

    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        app.MapPost("api/v1/identity/change-password", async (Request request, HttpContext httpContext, ISender sender) =>
        {
            if (!CallerContext.TryGetUserId(httpContext, out var userId))
                return Results.Unauthorized();

            var command = new ChangePasswordCommand(userId, request.CurrentPassword, request.NewPassword) { KeepSession = request.RefreshToken };
            var result = await sender.Send(command);

            return result.IsSuccess
                ? Results.Ok(new ApiResponse<object>(null))
                : ApiResults.Problem(result.Error);
        })
        .RequireAuthorization()
        .WithTags("Identity")
        .WithSummary("Change current user's password")
        .WithDescription("Authenticated user changes their own password by supplying the current password plus the new password. Used at the first sign-in (user.onFirstPassword in the sign-in answer) and from settings. The password they have now and the shared first one are refused. Every other phone or browser is signed out; send this one's refreshToken to keep it signed in. For forgotten passwords, use POST /identity/forgot-password + /identity/reset-password.")
        .Produces<ApiResponse<object>>(StatusCodes.Status200OK)
        .Produces<ApiResponse<object>>(StatusCodes.Status400BadRequest)
        .Produces<ApiResponse<object>>(StatusCodes.Status401Unauthorized);
    }
}
