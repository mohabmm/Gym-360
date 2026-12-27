using System.Security.Claims;
using GymApp.Common.Presentation;
using GymApp.Modules.Identity.Application.Queries.AdminUsers;
using MediatR;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Modules.Identity.Presentation.Endpoints;

/// <summary>
/// Which platform admin may change what (PRODUCT_SPEC 1.5). The "platform_admin" policy lets in all
/// four admin roles, which is right for reading; used on changes, a support or analyst account could
/// make itself a super admin, or delete one.
/// </summary>
internal static class AdminUserAccess
{
    private const string AdminRoleClaim = "adminRole";
    private const string SuperAdmin = "super_admin";
    private const string Admin = "admin";

    /// <summary>Support and analysts only look; admins and the super admin make changes.</summary>
    public static void AdminOrAbove(AuthorizationPolicyBuilder policy) =>
        policy.RequireAuthenticatedUser().RequireClaim(AdminRoleClaim, SuperAdmin, Admin);

    /// <summary>Changing another platform admin's account is the super admin's alone.</summary>
    public static RouteHandlerBuilder RequireSuperAdminForAdminAccounts(this RouteHandlerBuilder builder) =>
        builder.AddEndpointFilter(async (context, next) =>
        {
            var http = context.HttpContext;
            var isAllowed = http.User.HasClaim(AdminRoleClaim, SuperAdmin) || !await TargetIsAdminAsync(http);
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
