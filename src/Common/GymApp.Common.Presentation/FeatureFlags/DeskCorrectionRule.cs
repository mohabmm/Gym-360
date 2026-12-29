using System.Security.Claims;
using GymApp.Common.Application.FeatureFlags;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Common.Presentation.FeatureFlags;

/// <summary>
/// pt.desk_corrections: the owner and the manager always put a wrong sale or session right; reception does
/// too, unless the gym switched that off. The switch says who may do it, not whether it exists.
/// </summary>
public static class DeskCorrectionRule
{
    private static readonly string[] AlwaysMay = ["Owner", "Manager"];

    public static RouteHandlerBuilder RequireMayCorrect(this RouteHandlerBuilder builder) =>
        builder.AddEndpointFilter(async (context, next) =>
            await MayCorrectAsync(context.HttpContext)
                ? await next(context)
                : ApiResults.Problem(
                    $"FEATURE_DISABLED:{FeatureKeys.PtDeskCorrections}",
                    "In this gym the manager or the owner does this.",
                    StatusCodes.Status403Forbidden));

    private static async Task<bool> MayCorrectAsync(HttpContext http)
    {
        if (IsOwnerOrManager(http.User))
            return true;

        var raw = http.User.FindFirstValue("gymId") ?? http.Request.Headers["X-Gym-Id"].ToString();
        return Guid.TryParse(raw, out var gymId)
            && await http.RequestServices.GetRequiredService<IFeatureFlagService>()
                .IsEnabledAsync(gymId, FeatureKeys.PtDeskCorrections, http.RequestAborted);
    }

    private static bool IsOwnerOrManager(ClaimsPrincipal user) =>
        user.HasClaim("staffRole", "owner")
        || user.FindAll("staffSubRole").Any(c => AlwaysMay.Contains(c.Value, StringComparer.OrdinalIgnoreCase));
}
