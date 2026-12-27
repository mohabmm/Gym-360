using GymApp.Common.Presentation;
using GymApp.Modules.Communication.Application.Commands.RemoveDeviceToken;
using MediatR;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Routing;

namespace GymApp.Modules.Communication.Presentation.Endpoints.Notifications;

internal sealed class RemoveDeviceTokenEndpoint : IEndpoint
{
    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        app.MapDelete("api/v1/notifications/device-tokens", async (
            [FromBody] RemoveDeviceTokenRequest request,
            HttpContext http,
            ISender sender) =>
        {
            if (!CallerContext.TryGetUserId(http, out var userId))
                return Results.Unauthorized();

            var result = await sender.Send(new RemoveDeviceTokenCommand(userId, request.Token));

            return result.IsSuccess
                ? Results.NoContent()
                : ApiResults.Problem(result.Error);
        })
        .RequireAuthorization()
        .WithSummary("Remove FCM device token")
        .WithDescription("Called when the user signs out: this device stops getting the user's push notifications.")
        .Produces(204)
        .WithTags("Communication")
        .Produces<ApiResponse<object>>(400)
        .Produces<ApiResponse<object>>(401);
    }

    internal sealed record RemoveDeviceTokenRequest(string Token);
}
