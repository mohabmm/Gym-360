using GymApp.Modules.Billing.Application.Commands.PackagePayments;
using Microsoft.AspNetCore.Http;

namespace GymApp.Modules.Billing.Presentation.Endpoints;

internal static class DeskPackage
{
    /// <summary>The package in the caller's gym, with who is at the desk; null when no gym was selected.</summary>
    public static PackageAtTheDesk? Of(HttpContext http, Guid packageId) =>
        GymContext.Resolve(http) is { } gymId && UserContext.TryGetUserId(http, out var staffId)
            ? new PackageAtTheDesk(gymId, packageId, staffId)
            : null;
}
