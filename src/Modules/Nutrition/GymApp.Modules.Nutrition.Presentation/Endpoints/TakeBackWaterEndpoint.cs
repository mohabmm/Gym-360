using GymApp.Common.Presentation;
using GymApp.Modules.Nutrition.Application.Commands.TakeBackWater;
using MediatR;
using Microsoft.AspNetCore.Http;

namespace GymApp.Modules.Nutrition.Presentation.Endpoints;

internal sealed class TakeBackWaterEndpoint : IEndpoint
{
    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        app.MapDelete("api/v1/nutrition/water-log/entries/{entryId:guid}", async (Guid entryId, HttpContext http, ISender sender) =>
        {
            if (!CallerContext.TryGetUserId(http, out var userId))
                return Results.Unauthorized();

            var result = await sender.Send(new TakeBackWaterCommand(userId, entryId));

            return result.IsSuccess ? Results.NoContent() : ApiResults.Problem(result.Error);
        })
        .WithTags("Nutrition")
        .WithSummary("Take back a glass of water")
        .WithDescription("Removes one water entry the member added by mistake, and its amount from that day's total.")
        .Produces(StatusCodes.Status204NoContent)
        .Produces<ApiResponse<object>>(StatusCodes.Status401Unauthorized)
        .Produces<ApiResponse<object>>(StatusCodes.Status404NotFound)
        .RequireAuthorization();
    }
}
