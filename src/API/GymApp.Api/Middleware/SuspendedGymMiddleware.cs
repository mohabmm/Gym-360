using System.Security.Claims;
using GymApp.Common.Application.Errors;
using GymApp.Common.Application.Tenancy;
using GymApp.Common.Presentation;
using GymApp.Modules.Gyms.Shared;

namespace GymApp.Api.Middleware;

/// <summary>
/// Everyone of a gym that is suspended or closed looks and changes nothing until an admin lets the gym back in
/// (docs/01, "Gym Suspension Flow"); a person's own account stays theirs. Runs after tenant resolution.
/// </summary>
public sealed class SuspendedGymMiddleware
{
    private readonly RequestDelegate _next;

    public SuspendedGymMiddleware(RequestDelegate next) => _next = next;

    public async Task InvokeAsync(HttpContext context, ITenantContext tenant, IGymMembershipChecker gyms)
    {
        var refused = GymOf(context.User, tenant) is { } gymId
            && context.Request.ChangesTheGym()
            && await gyms.IsGymSuspendedAsync(gymId, context.RequestAborted);

        if (refused)
            await ApiResults.Problem(GymAccessErrors.GymSuspended.Code, GymAccessErrors.GymSuspended.Name, StatusCodes.Status403Forbidden)
                .ExecuteAsync(context);
        else
            await _next(context);
    }

    /// <summary>The gym the caller works or trains in; none for a platform admin, who may change any gym.</summary>
    private static Guid? GymOf(ClaimsPrincipal user, ITenantContext tenant)
    {
        if (user.Identity?.IsAuthenticated != true || user.HasClaim(c => c.Type == "adminRole"))
            return null;
        return tenant.GymId ?? (Guid.TryParse(user.FindFirstValue("gymId"), out var claimed) ? claimed : null);
    }
}
