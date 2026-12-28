using GymApp.Common.Presentation;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;

namespace GymApp.Api.Orchestration;

internal sealed class OwnerCreateGymStaffEndpoint : IEndpoint
{
    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        app.MapPost("api/v1/gyms/{gymId:guid}/staff/create", StaffAccounts.CreateAsync)
        .WithTags("Gyms")
        .WithSummary("Owner-callable: create a gym staff user and assign them to the gym")
        .WithDescription("Mirrors POST /api/v1/admin/gyms/{gymId}/staff/create but is callable by the gym owner (gym_owner_or_admin). Provisions a new User (role=GymStaff, activated), creates the gym membership, and assigns a StaffRole at the gym.")
        .Produces<ApiResponse<NewStaffResponse>>(201)
        .Produces<ApiResponse<object>>(400)
        .Produces<ApiResponse<object>>(401)
        .Produces<ApiResponse<object>>(403)
        .RequireAuthorization("gym_owner_or_admin");
    }
}
