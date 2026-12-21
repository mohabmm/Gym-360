using GymApp.Common.Presentation;
using GymApp.Modules.Gamification.Application.Commands.ModerateTestimonial;
using MediatR;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;

namespace GymApp.Modules.Gamification.Presentation.Endpoints.Trainers;

internal sealed class ModerateTestimonialEndpoint : IEndpoint
{
    internal sealed record ModerateTestimonialRequest(
        Guid TestimonialId,
        Guid GymId,
        bool IsApproved,
        Guid ModeratedBy);

    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        app.MapPost("api/v1/gamification/trainers/{trainerId:guid}/testimonials", async (
            Guid trainerId,
            ModerateTestimonialRequest request,
            HttpContext httpContext,
            ISender sender) =>
        {
            // The moderator is the signed-in staff member, not whoever the body names.
            var moderatedBy = CallerContext.TryGetUserId(httpContext, out var callerId)
                ? callerId
                : request.ModeratedBy;

            var command = new ModerateTestimonialCommand(
                request.TestimonialId,
                trainerId,
                request.GymId,
                request.IsApproved,
                moderatedBy);

            var result = await sender.Send(command);

            return result.IsSuccess
                ? Results.NoContent()
                : ApiResults.Problem(result.Error);
        })
        .RequireAuthorization("gym_owner_or_manager")
        .WithSummary("Moderate a trainer testimonial")
        .WithDescription("Approves or rejects a client testimonial on a trainer's profile; requires the testimonial_moderation feature to be enabled for the gym.")
        .Produces(204)
        .WithTags("Gamification")
        .Produces<ApiResponse<object>>(400)
        .Produces<ApiResponse<object>>(401)
        .Produces<ApiResponse<object>>(403)
        .Produces<ApiResponse<object>>(404);
    }
}
