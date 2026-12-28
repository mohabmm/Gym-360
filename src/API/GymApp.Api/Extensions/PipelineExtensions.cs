using GymApp.Api.Hubs;
using GymApp.Api.Middleware;
using GymApp.Common.Presentation;
using Serilog;

namespace GymApp.Api.Extensions;

/// <summary>
/// The HTTP middleware pipeline and endpoint mapping. Order is load-bearing —
/// see the inline notes (ForwardedHeaders first, CORS before the exception handler).
/// </summary>
public static class PipelineExtensions
{
    public static WebApplication UseApiPipeline(this WebApplication app)
    {
        // --- Pipeline ---
        // ForwardedHeaders FIRST: behind Dokploy/Traefik (or any reverse proxy), trust
        // X-Forwarded-Proto / X-Forwarded-For so Request.Scheme, Url.Action redirects,
        // and client-IP logging reflect the real client. Must run before auth/CORS.
        {
            var fwd = new Microsoft.AspNetCore.Builder.ForwardedHeadersOptions
            {
                ForwardedHeaders = Microsoft.AspNetCore.HttpOverrides.ForwardedHeaders.XForwardedFor
                    | Microsoft.AspNetCore.HttpOverrides.ForwardedHeaders.XForwardedProto
                    | Microsoft.AspNetCore.HttpOverrides.ForwardedHeaders.XForwardedHost,
            };
            fwd.KnownNetworks.Clear();
            fwd.KnownProxies.Clear();
            app.UseForwardedHeaders(fwd);
        }

        // UseCors must run before UseExceptionHandler so error responses keep CORS headers;
        // otherwise the browser surfaces a misleading "blocked by CORS" error masking the real 5xx.
        app.UseCors();
        app.UseExceptionHandler();
        app.UseSerilogRequestLogging();

        // Public, anonymous exercise demo animations (wwwroot/media, public-domain images).
        // Served before auth and tenant resolution; the images rarely change, so cache for 30 days.
        app.UseStaticFiles(new StaticFileOptions
        {
            OnPrepareResponse = ctx => ctx.Context.Response.Headers.CacheControl = "public, max-age=2592000",
        });

        if (app.Environment.IsDevelopment())
        {
            app.UseSwagger();
            app.UseSwaggerUI();
            app.MapGet("/", () => Results.Redirect("/swagger")).ExcludeFromDescription();
        }

        app.UseAuthentication();
        app.UseAuthorization();

        // Rate limiting (policies registered in AddApiServices) — after auth so
        // the limiter can partition by authenticated user id.
        app.UseRateLimiter();

        app.UseMiddleware<LookOnlyAdminsMiddleware>();

        // --- Tenant resolution (no-op when Tenancy:Mode=Soft) ---
        app.UseMiddleware<TenantResolutionMiddleware>();

        // --- Suspended gyms and support accounts look, but change nothing ---
        app.UseMiddleware<LookOnlyMiddleware>();

        // --- Feature flags: 403 FEATURE_DISABLED:<key> for features off in the caller's gym ---
        app.UseMiddleware<FeatureFlagEnforcementMiddleware>();

        // --- Health check endpoints ---
        // Live = this process answers, nothing more: the container is restarted when it fails, and a
        // restart does not bring back a database or Redis that is away for a moment.
        app.MapHealthChecks("/health/live", new Microsoft.AspNetCore.Diagnostics.HealthChecks.HealthCheckOptions
        {
            Predicate = _ => false
        });
        app.MapHealthChecks("/health/ready", new Microsoft.AspNetCore.Diagnostics.HealthChecks.HealthCheckOptions
        {
            Predicate = check => check.Tags.Contains("ready")
        });

        // --- SignalR hubs ---
        app.MapHub<ConfigHub>(ConfigHub.HubPath);
        app.MapHub<ChatHub>(ChatHub.HubPath);

        // --- Map module endpoints ---
        var endpointTypes = AppDomain.CurrentDomain.GetAssemblies()
            .Where(a => a.FullName?.StartsWith("GymApp") == true)
            .SelectMany(a => a.GetTypes())
            .Where(t => typeof(IEndpoint).IsAssignableFrom(t) && !t.IsInterface && !t.IsAbstract);

        foreach (var endpointType in endpointTypes)
        {
            var endpoint = (IEndpoint)Activator.CreateInstance(endpointType)!;
            endpoint.MapEndpoint(app);
        }

        return app;
    }
}
