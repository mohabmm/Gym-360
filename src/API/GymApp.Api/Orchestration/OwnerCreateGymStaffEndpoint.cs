using System.Security.Claims;
using GymApp.Common.Presentation;
using MediatR;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;

namespace GymApp.Api.Orchestration;

internal sealed class OwnerCreateGymStaffEndpoint : IEndpoint
{
    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        app.MapPost("api/v1/gyms/{gymId:guid}/staff/create",
            (Guid gymId, NewStaffRequest request, ClaimsPrincipal user, ISender sender, CancellationToken ct) =>
                MayGive(request.StaffSubRole, user)
                    ? StaffAccounts.CreateAsync(gymId, request, sender, ct)
                    : Task.FromResult(ApiResults.Problem("FORBIDDEN", "Only the owner can add another owner.", StatusCodes.Status403Forbidden)))
        .WithTags("Gyms")
        .WithSummary("Owner-callable: create a gym staff user and assign them to the gym")
        .WithDescription("Mirrors POST /api/v1/admin/gyms/{gymId}/staff/create but is callable by the gym owner or manager (PRODUCT_SPEC 1.4); a manager adds managers and receptionists only. Provisions a new User (role=GymStaff, activated), creates the gym membership, and assigns a StaffRole at the gym.")
        .Produces<ApiResponse<NewStaffResponse>>(201)
        .Produces<ApiResponse<object>>(400)
        .Produces<ApiResponse<object>>(401)
        .Produces<ApiResponse<object>>(403)
        .RequireAuthorization("gym_owner_manager_or_admin");
    }

    private static readonly string[] BelowOwner = ["Manager", "Receptionist"];

    /// <summary>A manager gives no role above their own.</summary>
    private static bool MayGive(string? role, ClaimsPrincipal user) =>
        string.IsNullOrWhiteSpace(role) || BelowOwner.Contains(role, StringComparer.OrdinalIgnoreCase) || OwnsTheGym(user);

    private static bool OwnsTheGym(ClaimsPrincipal user) =>
        user.IsAdminOrAbove()
        || user.HasClaim("staffRole", "owner")
        || user.HasClaim(c => c.Type == "staffSubRole" && c.Value.Equals("Owner", StringComparison.OrdinalIgnoreCase));
}
