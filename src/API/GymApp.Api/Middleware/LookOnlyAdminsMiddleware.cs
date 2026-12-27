using GymApp.Common.Presentation;

namespace GymApp.Api.Middleware;

/// <summary>
/// Support and analyst accounts look at the whole platform and change none of it (PRODUCT_SPEC 1.5).
/// A gym's own addresses let any platform admin in, which is right for reading; here every change but
/// one to their own account is refused, so an address added later cannot forget it.
/// </summary>
public sealed class LookOnlyAdminsMiddleware
{
    private static readonly PathString[] TheirOwnAccount =
    [
        "/api/v1/identity", "/api/v1/communication/notifications", "/api/v1/communication/notification-preferences",
        "/api/v1/notifications", "/api/v1/observability",
    ];

    private static readonly PathString OtherAccounts = "/api/v1/identity/users";

    private readonly RequestDelegate _next;

    public LookOnlyAdminsMiddleware(RequestDelegate next) => _next = next;

    public Task InvokeAsync(HttpContext context) =>
        IsLookOnly(context) && IsChangeOfOthers(context.Request)
            ? ApiResults.Problem("FORBIDDEN", "Support and analyst accounts can look but not change.", StatusCodes.Status403Forbidden)
                .ExecuteAsync(context)
            : _next(context);

    private static bool IsLookOnly(HttpContext context) =>
        context.User.HasClaim(claim => claim.Type == "adminRole") && !context.User.IsAdminOrAbove();

    private static bool IsChangeOfOthers(HttpRequest request) =>
        request.Path.StartsWithSegments("/api")
        && !HttpMethods.IsGet(request.Method) && !HttpMethods.IsHead(request.Method) && !HttpMethods.IsOptions(request.Method)
        && (request.Path.StartsWithSegments(OtherAccounts) || !TheirOwnAccount.Any(own => request.Path.StartsWithSegments(own)));
}
