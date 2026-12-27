using GymApp.Common.Presentation;
using GymApp.Modules.Nutrition.Application.DTOs;
using GymApp.Modules.Nutrition.Application.Queries.GetMealPlans;
using MediatR;
using Microsoft.AspNetCore.Http;

namespace GymApp.Modules.Nutrition.Presentation.Endpoints;

internal sealed class GetMealPlansEndpoint : IEndpoint
{
    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        app.MapGet("api/v1/nutrition/meal-plans", async (
            Guid trainerId,
            Guid gymId,
            HttpContext http,
            ISender sender) =>
        {
            if (!UserContext.TryGetUserId(http, out var callerId))
                return Results.Unauthorized();

            var query = new GetMealPlansQuery(trainerId, gymId, callerId);

            var result = await sender.Send(query);

            return result.IsSuccess
                ? ApiResults.Ok(result.Value)
                : ApiResults.Problem(result.Error);
        })
        .WithTags("Nutrition")
        .WithSummary("List trainer meal plans")
        .WithDescription("Returns all meal plans created by a trainer at a given gym, including client-assigned plans; the trainer also sees their own templates.")
        .Produces<ApiResponse<List<MealPlanDto>>>(StatusCodes.Status200OK)
        .Produces<ApiResponse<object>>(StatusCodes.Status401Unauthorized)
        .RequireAuthorization();
    }
}
