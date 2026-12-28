using System.Security.Claims;
using GymApp.Common.Application.Errors;
using GymApp.Common.Application.Tenancy;
using GymApp.Common.Domain;
using GymApp.Common.Presentation;
using GymApp.Modules.Gyms.Shared;

namespace GymApp.Api.Middleware;

/// <summary>
/// Refuses changes from those who may only look:
/// <list type="bullet">
/// <item>everyone of a gym that is suspended or closed, until an admin lets it back in (docs/01, "Gym Suspension Flow");</item>
/// <item>support and analyst accounts, on every address, also the ones they share with a gym's own staff (PRODUCT_SPEC 1.5).</item>
/// </list>
/// A person's own account (password, profile, deleting it) stays theirs. Runs after tenant resolution.
/// </summary>
public sealed class LookOnlyMiddleware
{
    private const string Api = "/api/v1/";

    /// <summary>What a person does with their own account and phone, not with the gym.</summary>
    private static readonly string[] OwnThings =
    {
        "/api/v1/identity/", "/api/v1/notifications/device-tokens", "/api/v1/communication/notifications/", "/api/v1/observability/",
    };

    /// <summary>The desk's changes to other people's accounts, under the identity addresses.</summary>
    private const string OtherPeople = "/api/v1/identity/users/";

    private static readonly Error SupportOnlyLooks = new("FORBIDDEN", "Support and analyst accounts can look, but not change anything.");

    private readonly RequestDelegate _next;

    public LookOnlyMiddleware(RequestDelegate next) => _next = next;

    public async Task InvokeAsync(HttpContext context, ITenantContext tenant, IGymMembershipChecker gyms)
    {
        var refusal = IsChange(context) ? await RefusalAsync(context, tenant, gyms) : null;
        if (refusal is null)
            await _next(context);
        else
            await ApiResults.Problem(refusal.Code, refusal.Name, StatusCodes.Status403Forbidden).ExecuteAsync(context);
    }

    private static bool IsChange(HttpContext context)
    {
        var (method, path) = (context.Request.Method, context.Request.Path);
        var onlyReads = HttpMethods.IsGet(method) || HttpMethods.IsHead(method) || HttpMethods.IsOptions(method);
        return !onlyReads
            && context.User.Identity?.IsAuthenticated == true
            && path.StartsWithIgnoringCase(Api)
            && (path.StartsWithIgnoringCase(OtherPeople) || !OwnThings.Any(own => path.StartsWithIgnoringCase(own)));
    }

    private static async Task<Error?> RefusalAsync(HttpContext context, ITenantContext tenant, IGymMembershipChecker gyms)
    {
        var user = context.User;
        if (user.HasClaim(c => c.Type == "adminRole"))
            return user.IsAdminOrAbove() ? null : SupportOnlyLooks;

        var gymId = tenant.GymId ?? ClaimedGym(user);
        var closed = gymId is { } id && await gyms.IsGymSuspendedAsync(id, context.RequestAborted);
        return closed ? GymAccessErrors.GymSuspended : null;
    }

    private static Guid? ClaimedGym(ClaimsPrincipal user) =>
        Guid.TryParse(user.FindFirstValue("gymId"), out var gymId) ? gymId : null;
}

internal static class RequestPathExtensions
{
    public static bool StartsWithIgnoringCase(this PathString path, string start) =>
        path.Value?.StartsWith(start, StringComparison.OrdinalIgnoreCase) == true;
}
