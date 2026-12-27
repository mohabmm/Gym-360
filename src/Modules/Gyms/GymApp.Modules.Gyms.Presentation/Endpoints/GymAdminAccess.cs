using Microsoft.AspNetCore.Authorization;

namespace GymApp.Modules.Gyms.Presentation.Endpoints;

/// <summary>
/// Adding, approving, suspending and deleting gyms (PRODUCT_SPEC 1.5): admins and the super admin.
/// The "platform_admin" policy also lets in support and analyst accounts, who may only look.
/// </summary>
internal static class GymAdminAccess
{
    public static void AdminOrAbove(AuthorizationPolicyBuilder policy) =>
        policy.RequireAuthenticatedUser().RequireClaim("adminRole", "super_admin", "admin");
}
