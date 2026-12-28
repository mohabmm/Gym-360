using GymApp.Common.Presentation;
using GymApp.Modules.Identity.Application.Commands.SendOtp;
using MediatR;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;

namespace GymApp.Modules.Identity.Presentation.Endpoints;

internal sealed class SendOtpEndpoint : IEndpoint
{
    internal sealed record Request(Guid UserId, string Purpose);

    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        app.MapPost("api/v1/identity/send-otp", async (Request request, HttpContext httpContext, ISender sender) =>
        {
            // Codes go to the caller's own inbox: anybody else's could be flooded, and their five an hour used up.
            if (!CallerContext.TryGetUserId(httpContext, out var callerId) || callerId != request.UserId)
                return Results.Forbid();

            var command = new SendOtpCommand(request.UserId, request.Purpose);

            var result = await sender.Send(command);

            return result.IsSuccess
                ? Results.Ok(new ApiResponse<object>(null))
                : ApiResults.Problem(result.Error);
        })
        .WithTags("Identity")
        .WithSummary("Send OTP to the user")
        .WithDescription("Generates and sends a one-time password (OTP) for the signed-in user and a purpose (e.g., phone verification, email verification).")
        .Produces<ApiResponse<object>>(StatusCodes.Status200OK)
        .Produces<ApiResponse<object>>(StatusCodes.Status400BadRequest)
        .Produces<ApiResponse<object>>(StatusCodes.Status401Unauthorized)
        .Produces(StatusCodes.Status403Forbidden)
        .RequireAuthorization();
    }
}
