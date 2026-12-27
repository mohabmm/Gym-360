using GymApp.Common.Presentation;
using GymApp.Modules.Billing.Application.Abstractions;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Modules.Billing.Presentation.Endpoints.Admin;

/// <summary>
/// Plans and features are edited in one shared catalog; every gym works from its own copy of it.
/// </summary>
internal static class PlanCatalogEndpoints
{
    /// <summary>The endpoint edits the catalog: a successful change is copied to every gym right away.</summary>
    public static RouteHandlerBuilder ChangesPlanCatalog(this RouteHandlerBuilder endpoint) =>
        endpoint.UsesSharedCatalog().AddEndpointFilter(PublishAfterSuccessAsync);

    private static async ValueTask<object?> PublishAfterSuccessAsync(
        EndpointFilterInvocationContext context, EndpointFilterDelegate next)
    {
        var response = await next(context);
        if (response is IStatusCodeHttpResult { StatusCode: null or < 300 })
        {
            var http = context.HttpContext;
            await http.RequestServices.GetRequiredService<IPlanCatalogPublisher>().PublishAsync(http.RequestAborted);
        }

        return response;
    }
}
