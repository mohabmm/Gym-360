using GymApp.Common.Presentation;
using GymApp.Modules.Gyms.Application.Commands.UpdateTrainerProfile;
using MediatR;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;

namespace GymApp.Modules.Gyms.Presentation.Endpoints;

/// <summary>What a coach writes about themselves: only their own page, in a gym they work in.</summary>
internal sealed class UpdateMyTrainerPageEndpoint : IEndpoint
{
    internal sealed record Request(string? Bio, IReadOnlyList<string>? Specializations);

    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        app.MapPut("api/v1/gyms/{gymId:guid}/trainers/me/profile", async (Guid gymId, Request request, HttpContext http, ISender sender) =>
        {
            if (!CallerContext.TryGetUserId(http, out var coachId))
                return Results.Unauthorized();

            var result = await sender.Send(new UpdateTrainerProfileCommand(gymId, coachId, request.Bio, request.Specializations));
            return result.IsSuccess ? Results.Ok(new ApiResponse<object>(null)) : ApiResults.Problem(result.Error);
        })
        .WithTags("Gyms")
        .WithSummary("The coach's own words and specialities on the page their clients open")
        .WithDescription("Either field can be omitted to leave it unchanged; an empty bio takes it off.")
        .Produces<ApiResponse<object>>(200)
        .Produces<ApiResponse<object>>(404)
        .RequireAuthorization();
    }
}
