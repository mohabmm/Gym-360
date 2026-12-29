using System.Security.Claims;
using GymApp.Common.Presentation;
using GymApp.Modules.Gyms.Application.Commands.StaffLeaves;
using MediatR;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;

namespace GymApp.Modules.Gyms.Presentation.Endpoints;

internal sealed class StaffLeavesEndpoint : IEndpoint
{
    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        app.MapPost("api/v1/gyms/{gymId:guid}/staff/{userId:guid}/leave",
            async (Guid gymId, Guid userId, ClaimsPrincipal user, ISender sender) =>
        {
            if (!MemberAccess.TryGetUserId(user, out var pressedBy))
                return Results.Unauthorized();

            var result = await sender.Send(new StaffLeavesCommand(gymId, userId, new LetGoBy(pressedBy, IsOwner(user))));

            return result.IsSuccess
                ? Results.Ok(new ApiResponse<object>(null))
                : ApiResults.Problem(result.Error);
        })
        .WithTags("Gyms")
        .WithSummary("A receptionist or manager no longer works at the gym")
        .WithDescription("Ends their access at once, on phones still signed in too, and frees the account for another gym. Their name stays on what they did, and they can be added again. The owner may do it for managers and receptionists, a manager for receptionists. Sending it again is fine.")
        .Produces<ApiResponse<object>>(200)
        .Produces<ApiResponse<object>>(401)
        .Produces<ApiResponse<object>>(403)
        .Produces<ApiResponse<object>>(404)
        .RequireAuthorization()
        .RequireGymRole(GymRoleLevel.OwnerOrManager);
    }

    // The platform's support acts for the owner.
    private static bool IsOwner(ClaimsPrincipal user) =>
        MemberAccess.IsPlatformAdmin(user)
        || string.Equals(user.FindFirstValue("staffRole"), "owner", StringComparison.OrdinalIgnoreCase)
        || string.Equals(user.FindFirstValue("staffSubRole"), "Owner", StringComparison.OrdinalIgnoreCase);
}
