using GymApp.Common.Presentation;
using GymApp.Modules.Gyms.Application.DTOs;
using GymApp.Modules.Gyms.Application.Queries.GetAnnouncements;
using MediatR;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;

namespace GymApp.Modules.Gyms.Presentation.Endpoints;

internal sealed class GetAnnouncementsEndpoint : IEndpoint
{
    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        app.MapGet("api/v1/gyms/{gymId:guid}/announcements", async (
            Guid gymId,
            int page,
            int pageSize,
            HttpContext http,
            ISender sender) =>
        {
            var isStaff = GymRoleAccess.IsAllowed(http.User, gymId, GymRoleLevel.Staff);
            var query = new GetAnnouncementsQuery(gymId, page, pageSize, IncludeDrafts: isStaff);

            var result = await sender.Send(query);

            return result.IsSuccess
                ? ApiResults.Ok(result.Value)
                : ApiResults.Problem(result.Error);
        })
        .WithTags("Gyms")
        .WithSummary("Get paginated gym announcements")
        .WithDescription("Returns a paginated list of announcements for the gym, ordered by publication date descending. Staff of the gym and platform admins also get drafts; members and coaches only what is published.")
        .Produces<ApiResponse<PagedResponse<AnnouncementDto>>>(200)
        .Produces<ApiResponse<object>>(401)
        .Produces<ApiResponse<object>>(404)
        .RequireAuthorization();
    }
}
