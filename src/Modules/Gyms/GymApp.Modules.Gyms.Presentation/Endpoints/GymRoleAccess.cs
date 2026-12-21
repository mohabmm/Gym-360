using System.Security.Claims;
using GymApp.Common.Presentation;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;

namespace GymApp.Modules.Gyms.Presentation.Endpoints;

/// <summary>Who may call a gym-scoped <c>/gyms/{gymId}/…</c> endpoint, besides platform admins.</summary>
internal enum GymRoleLevel
{
    /// <summary>Any staff of the gym (owner, manager, receptionist).</summary>
    Staff,

    /// <summary>Owner or manager of the gym (staff permission matrix: settings, classes, announcements, staff).</summary>
    OwnerOrManager,

    /// <summary>Any staff of the gym, or a coach of the gym.</summary>
    StaffOrTrainer,
}

/// <summary>
/// Role checks for gym endpoints that used to require only a signed-in user. Without them a
/// member of the gym could change opening and seasonal hours, sections and session rules,
/// create or cancel classes, post announcements, read the check-in log, class attendance,
/// analytics, staff list and coach rates, or start a data import.
///
/// TenantResolutionMiddleware already rejects a route gym that differs from the token's gym;
/// this adds the role check inside the gym. Rules follow the staff permission matrix in
/// docs/01 ("Staff Roles &amp; Permissions") and the gym app's own matrix (core/permissions.dart).
/// </summary>
internal static class GymRoleAccess
{
    public static bool IsAllowed(ClaimsPrincipal user, Guid gymId, GymRoleLevel level)
    {
        if (MemberAccess.IsPlatformAdmin(user))
            return true;

        if (!MemberAccess.IsScopedToGym(user, gymId))
            return false;

        return level switch
        {
            GymRoleLevel.Staff => MemberAccess.IsStaff(user),
            GymRoleLevel.OwnerOrManager => MemberAccess.IsStaff(user) && IsOwnerOrManager(user),
            GymRoleLevel.StaffOrTrainer => MemberAccess.IsStaff(user) || MemberAccess.IsTrainer(user),
            _ => false,
        };
    }

    public static bool IsOwnerOrManager(ClaimsPrincipal user) =>
        string.Equals(user.FindFirstValue("staffRole"), "owner", StringComparison.OrdinalIgnoreCase) ||
        user.FindAll("staffSubRole").Any(c =>
            string.Equals(c.Value, "Owner", StringComparison.OrdinalIgnoreCase) ||
            string.Equals(c.Value, "Manager", StringComparison.OrdinalIgnoreCase));

    /// <summary>Rejects the request with 403 unless the caller satisfies <paramref name="level"/> for the route's gym.</summary>
    public static RouteHandlerBuilder RequireGymRole(this RouteHandlerBuilder builder, GymRoleLevel level) =>
        builder.AddEndpointFilter(async (context, next) =>
        {
            var http = context.HttpContext;
            var gymId = MemberAccess.RouteGuid(http, "gymId");
            if (gymId is null || !IsAllowed(http.User, gymId.Value, level))
            {
                return ApiResults.Problem(
                    "FORBIDDEN", "You are not allowed to do this at this gym.", 403);
            }

            return await next(context);
        });
}
