using GymApp.Common.Presentation;
using GymApp.Modules.Gyms.Application.DTOs;
using GymApp.Modules.Gyms.Application.Queries.GetTrainerWork;
using MediatR;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;

namespace GymApp.Modules.Gyms.Presentation.Endpoints;

internal sealed class GetTrainerWorkEndpoint : IEndpoint
{
    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        app.MapGet("api/v1/gyms/{gymId:guid}/trainers/{trainerId:guid}/work",
            async (Guid gymId, Guid trainerId, ISender sender) =>
        {
            var result = await sender.Send(new GetTrainerWorkQuery(gymId, trainerId));

            return result.IsSuccess
                ? ApiResults.Ok(result.Value)
                : ApiResults.Problem(result.Error);
        })
        .WithTags("Gyms")
        .WithSummary("A coach's clients, their sessions left, and the sessions given this month")
        .WithDescription("For the desk. Also answers for a coach who left, whose clients may still wait for another one.")
        .Produces<ApiResponse<TrainerWorkDto>>(200)
        .Produces<ApiResponse<object>>(401)
        .Produces<ApiResponse<object>>(403)
        .Produces<ApiResponse<object>>(404)
        .RequireAuthorization()
        .RequireGymRole(GymRoleLevel.Staff);
    }
}
