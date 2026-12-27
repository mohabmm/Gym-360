using GymApp.Common.Presentation;
using GymApp.Modules.Identity.Application.Queries.AdminUsers;
using MediatR;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Modules.Identity.Presentation.Endpoints;

/// <summary>An admin account may be changed by the super admin only (PRODUCT_SPEC 1.5).</summary>
internal static class AdminUserAccess
{
    /// <summary>Changing another platform admin's account is the super admin's alone.</summary>
    public static RouteHandlerBuilder RequireSuperAdminForAdminAccounts(this RouteHandlerBuilder builder) =>
        builder.AddEndpointFilter(async (context, next) =>
        {
            var http = context.HttpContext;
            var isAllowed = http.User.IsSuperAdmin() || !await TargetIsAdminAsync(http);
            return isAllowed
                ? await next(context)
                : ApiResults.Problem("FORBIDDEN", "Only a super admin can change another admin's account.", 403);
        });

    private static async Task<bool> TargetIsAdminAsync(HttpContext http)
    {
        if (!Guid.TryParse(http.Request.RouteValues["userId"]?.ToString(), out var userId))
            return false;

        var sender = http.RequestServices.GetRequiredService<ISender>();
        var target = await sender.Send(new GetAdminUserByIdQuery(userId), http.RequestAborted);
        return target.IsSuccess && target.Value.Role == "platform_admin";
    }
}
