using System.Security.Claims;
using Microsoft.AspNetCore.Authorization;

namespace GymApp.Common.Presentation;

/// <summary>
/// Which platform admin may change what (PRODUCT_SPEC 1.5). The "platform_admin" policy lets in all
/// four admin roles, which is right for reading; support and analyst accounts may only look, so every
/// change (gyms, their people, plans, features, deploys) asks for an admin or the super admin.
/// </summary>
public static class PlatformAdminAccess
{
    private const string AdminRoleClaim = "adminRole";
    private const string SuperAdmin = "super_admin";
    private const string Admin = "admin";

    public static void AdminOrAbove(AuthorizationPolicyBuilder policy) =>
        policy.RequireAuthenticatedUser().RequireClaim(AdminRoleClaim, SuperAdmin, Admin);

    public static bool IsAdminOrAbove(this ClaimsPrincipal user) => user.IsSuperAdmin() || user.HasClaim(AdminRoleClaim, Admin);

    public static bool IsSuperAdmin(this ClaimsPrincipal user) => user.HasClaim(AdminRoleClaim, SuperAdmin);
}
