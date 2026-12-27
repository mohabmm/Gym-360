using GymApp.Common.Presentation;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;

namespace GymApp.Api.Orchestration;

internal sealed class AdminCreateGymStaffEndpoint : IEndpoint
{
    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        app.MapPost("api/v1/admin/gyms/{gymId:guid}/staff/create", StaffAccounts.CreateAsync)
        .WithTags("Admin", "Gyms")
        .WithSummary("Create a gym staff user and assign them to the gym")
        .WithDescription("Provisions a new User (role=GymStaff, activated), creates a gym membership, and assigns a StaffRole at the gym (Owner/Manager/Receptionist). If the email is already in use, the existing user is reused only if they have no active gym membership. Requires an admin or the super admin.")
        .Produces<ApiResponse<NewStaffResponse>>(201)
        .Produces<ApiResponse<object>>(400)
        .Produces<ApiResponse<object>>(401)
        .Produces<ApiResponse<object>>(403)
        .RequireAuthorization(PlatformAdminAccess.AdminOrAbove);
    }
}
