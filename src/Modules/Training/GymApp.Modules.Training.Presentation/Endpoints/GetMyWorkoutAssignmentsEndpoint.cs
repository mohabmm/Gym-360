using GymApp.Common.Presentation;
using GymApp.Modules.Training.Application.DTOs;
using GymApp.Modules.Training.Application.Queries.GetMyWorkoutAssignments;
using MediatR;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Routing;

namespace GymApp.Modules.Training.Presentation.Endpoints;

internal sealed class GetMyWorkoutAssignmentsEndpoint : IEndpoint
{
    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        app.MapGet("api/v1/training/workout-assignments", async (
            HttpContext httpContext,
            [FromHeader(Name = "X-Gym-Id")] Guid? gymId,
            [FromQuery] Guid? clientId,
            ISender sender) =>
        {
            if (!UserContext.TryGetUserId(httpContext, out var userId))
                return Results.Unauthorized();

            if (gymId is null || gymId == Guid.Empty)
                return ApiResults.Problem("GYM_CONTEXT_REQUIRED", "The X-Gym-Id header is required.", 400);

            // A trainer passes clientId to see the assignments they made for that
            // client. Without it, the caller gets their own assignments.
            var query = clientId is { } id && id != Guid.Empty && id != userId
                ? new GetMyWorkoutAssignmentsQuery(id, gymId.Value, TrainerId: userId)
                : new GetMyWorkoutAssignmentsQuery(userId, gymId.Value);

            var result = await sender.Send(query);

            return result.IsSuccess
                ? ApiResults.Ok(result.Value)
                : ApiResults.Problem(result.Error);
        })
        .WithTags("Training")
        .WithSummary("Get workout assignments for the authenticated trainee")
        .WithDescription("Returns all workout and program assignments for the authenticated user at the specified gym. With clientId, returns the assignments the caller made for that client.")
        .Produces<ApiResponse<List<WorkoutAssignmentDto>>>(200)
        .Produces<ApiResponse<object>>(400)
        .Produces<ApiResponse<object>>(401)
        .RequireAuthorization();
    }
}
