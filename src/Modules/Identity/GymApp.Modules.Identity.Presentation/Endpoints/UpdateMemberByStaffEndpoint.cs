using System.Security.Claims;
using GymApp.Common.Presentation;
using GymApp.Modules.Identity.Application.Commands.UpdateMemberByStaff;
using MediatR;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;

namespace GymApp.Modules.Identity.Presentation.Endpoints;

/// <summary>Staff fix a member's name or phone from the gym app's Edit Member screen.</summary>
internal sealed class UpdateMemberByStaffEndpoint : IEndpoint
{
    internal sealed record Request(string? FirstName, string? LastName, string? Phone);

    internal sealed record MemberRoute(Guid GymId, Guid MemberId);

    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        app.MapPut("api/v1/gyms/{gymId:guid}/members/{memberId:guid}", async (
            [AsParameters] MemberRoute route,
            Request request,
            HttpContext http,
            ISender sender) =>
        {
            if (!IsScopedToGym(http.User, route.GymId))
                return ApiResults.Problem("FORBIDDEN", "You can only edit members of your own gym.", StatusCodes.Status403Forbidden);

            var result = await sender.Send(new UpdateMemberByStaffCommand(
                route.GymId, route.MemberId, request.FirstName, request.LastName, request.Phone));

            return result.IsSuccess
                ? Results.Ok(new ApiResponse<object>(null))
                : ApiResults.Problem(result.Error);
        })
        .WithTags("Identity")
        .WithSummary("Update a gym member's name or phone (staff)")
        .WithDescription("Lets gym staff correct a member's first name, last name or phone. Omitted fields keep their value. The email is not changed because the member signs in with it.")
        .Produces<ApiResponse<object>>(StatusCodes.Status200OK)
        .Produces<ApiResponse<object>>(StatusCodes.Status400BadRequest)
        .Produces<ApiResponse<object>>(StatusCodes.Status403Forbidden)
        .Produces<ApiResponse<object>>(StatusCodes.Status404NotFound)
        .RequireAuthorization("gym_staff");
    }

    // The token's gym must be the route's. An owner without a selected gym carries no
    // gym claim; tenant resolution has already checked they own the route's gym.
    private static bool IsScopedToGym(ClaimsPrincipal user, Guid gymId)
    {
        var gymClaim = user.FindFirstValue("gymId");
        if (!string.IsNullOrEmpty(gymClaim))
            return Guid.TryParse(gymClaim, out var tokenGymId) && tokenGymId == gymId;

        return string.Equals(user.FindFirstValue("staffRole"), "owner", StringComparison.OrdinalIgnoreCase);
    }
}
