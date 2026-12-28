using GymApp.Common.Presentation;

namespace GymApp.Api.Middleware;

/// <summary>
/// Support and analyst accounts look at the whole platform and change none of it (PRODUCT_SPEC 1.5).
/// A gym's own addresses let any platform admin in, which is right for reading; here every change but
/// one to their own account is refused, so an address added later cannot forget it.
/// </summary>
public sealed class LookOnlyAdminsMiddleware
{
    private readonly RequestDelegate _next;

    public LookOnlyAdminsMiddleware(RequestDelegate next) => _next = next;

    public Task InvokeAsync(HttpContext context) =>
        IsLookOnly(context) && context.Request.ChangesTheGym()
            ? ApiResults.Problem("FORBIDDEN", "Support and analyst accounts can look but not change.", StatusCodes.Status403Forbidden)
                .ExecuteAsync(context)
            : _next(context);

    private static bool IsLookOnly(HttpContext context) =>
        context.User.HasClaim(claim => claim.Type == "adminRole") && !context.User.IsAdminOrAbove();
}
