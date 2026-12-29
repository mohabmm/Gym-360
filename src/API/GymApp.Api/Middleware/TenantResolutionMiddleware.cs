using System.Security.Claims;
using System.Text.Json;
using GymApp.Common.Application.Tenancy;
using GymApp.Common.Infrastructure.Tenancy;
using GymApp.Common.Presentation;
using GymApp.Modules.Identity.Shared;
using Microsoft.Extensions.Options;

namespace GymApp.Api.Middleware;

public sealed class TenantResolutionMiddleware
{
    private static readonly JsonSerializerOptions ErrorJsonOptions = new()
    {
        PropertyNamingPolicy = JsonNamingPolicy.CamelCase,
    };

    private readonly RequestDelegate _next;
    private readonly ILogger<TenantResolutionMiddleware> _logger;

    public TenantResolutionMiddleware(RequestDelegate next, ILogger<TenantResolutionMiddleware> logger)
    {
        _next = next;
        _logger = logger;
    }

    public async Task InvokeAsync(
        HttpContext context,
        ITenantContextAccessor accessor,
        IOptions<TenancyOptions> options)
    {
        if (options.Value.Mode == TenancyMode.Soft)
        {
            // Pass-through: no per-gym schema routing.
            await _next(context);
            return;
        }

        var request = new TenantRequest(context, accessor, TryGetRouteGymId(context));

        try
        {
            if (await ResolveAsync(request) == ResolutionOutcome.Continue)
                await _next(context);
        }
        catch (Exception ex) when (AskedForAGymWithoutOne(request, ex))
        {
            await WriteErrorAsync(context, NoGym);
        }
        finally
        {
            accessor.Reset();
        }
    }

    private static async Task<ResolutionOutcome> ResolveAsync(TenantRequest request)
    {
        if (request.IsSignedIn && await ResolveAuthenticatedTenantAsync(request) == ResolutionOutcome.Rejected)
            return ResolutionOutcome.Rejected;

        // Gym-scoped guard: if the route carries a gymId and tenant resolution failed,
        // short-circuit with 404 rather than letting EF run a query against the default
        // "gyms" schema (which has no tables in Hard mode and produces a 500).
        if (request.RouteGymId is not { } gymId || request.Accessor.IsResolved)
            return ResolutionOutcome.Continue;

        await WriteErrorAsync(request.Context, GymNotFound(gymId));
        return ResolutionOutcome.Rejected;
    }

    private static bool AskedForAGymWithoutOne(TenantRequest request, Exception ex) =>
        request.CanStillBeRefused && MissingGymTables.IsBehind(ex);

    /// <summary>Per-request state shared by the resolution steps.</summary>
    private sealed record TenantRequest(HttpContext Context, ITenantContextAccessor Accessor, Guid? RouteGymId)
    {
        public ClaimsPrincipal User => Context.User;

        public bool IsSignedIn => User.Identity is { IsAuthenticated: true };

        /// <summary>No gym was found for it, and no part of an answer has left yet.</summary>
        public bool CanStillBeRefused => !Accessor.IsResolved && !Context.Response.HasStarted;

        public bool UsesSharedCatalog => Context.GetEndpoint()?.Metadata.GetMetadata<SharedCatalogMetadata>() is not null;

        /// <summary>The gym an app or site names beside the address, when the address itself names none.</summary>
        public Guid? NamedGymId => RouteGymId
            ?? GymIn(Context.Request.Headers["X-Gym-Id"].FirstOrDefault())
            ?? GymIn(Context.Request.Query["gymId"].FirstOrDefault());

        /// <summary>Most pages answer the platform's people about a gym only when the address itself names it.</summary>
        public Guid? GymAskedByPlatform =>
            Context.GetEndpoint()?.Metadata.GetMetadata<NamedGymMetadata>() is null ? RouteGymId : NamedGymId;

        private static Guid? GymIn(string? text) => Guid.TryParse(text, out var gymId) ? gymId : null;

        public Guid? UserId =>
            Guid.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? User.FindFirstValue("sub"), out var id) ? id : null;

        public bool IsReadByFormerMember =>
            User.IsInRole("trainee") && !RouteGymId.HasValue && HttpMethods.IsGet(Context.Request.Method);

        public CancellationToken Aborted => Context.RequestAborted;

        public IGymRegistry? Registry => Context.RequestServices.GetService<IGymRegistry>();
    }

    private enum ResolutionOutcome
    {
        Continue,
        Rejected,
    }

    private static async Task<ResolutionOutcome> ResolveAuthenticatedTenantAsync(TenantRequest request)
    {
        var scope = PrincipalScope.From(request.User);

        if (Guid.TryParse(request.User.FindFirstValue("gymId"), out var gymId))
            return await ResolveFromGymClaimAsync(request, new GymClaim(gymId, scope));

        if (scope.IsOwnerScope)
            await ResolveOwnerAsync(request);
        else if (scope.IsPlatformAdmin)
            await ResolvePlatformAdminAsync(request);
        else if (request.IsReadByFormerMember)
            await ResolveFormerMemberAsync(request);

        return ResolutionOutcome.Continue;
    }

    /// <summary>
    /// A member the gym took off its list: their sign-in names no gym, and what is theirs (packages, notices,
    /// progress) is still in that gym's tables. They may read it; the gym's own pages stay closed.
    /// </summary>
    private static async Task ResolveFormerMemberAsync(TenantRequest request)
    {
        if (request.Registry is not { } registry || request.UserId is not { } member)
            return;

        var formerGym = await request.Context.RequestServices.GetRequiredService<IFormerGymLookup>().OfMemberAsync(member, request.Aborted);
        if (formerGym is { } gymId && await registry.FindAsync(gymId, request.Aborted) is { } registration)
            request.Accessor.Set(registration.GymId, registration.SchemaPrefix, isOwnerScope: false);
    }

    private readonly record struct PrincipalScope(bool IsOwnerScope, bool IsPlatformAdmin)
    {
        public static PrincipalScope From(ClaimsPrincipal user)
        {
            var principalType = user.FindFirstValue("principalType");
            return new PrincipalScope(
                IsOwnerScope: string.Equals(principalType, "Owner", StringComparison.OrdinalIgnoreCase),
                IsPlatformAdmin: string.Equals(principalType, "PlatformAdmin", StringComparison.OrdinalIgnoreCase));
        }
    }

    /// <summary>A parsed <c>gymId</c> JWT claim together with the principal's scope.</summary>
    private readonly record struct GymClaim(Guid GymId, PrincipalScope Scope)
    {
        // Platform admins may cross gyms freely.
        public bool ForbidsRouteGym(TenantRequest request) =>
            request.RouteGymId.HasValue && request.RouteGymId.Value != GymId && !Scope.IsPlatformAdmin;
    }

    private static async Task<ResolutionOutcome> ResolveFromGymClaimAsync(TenantRequest request, GymClaim claim)
    {
        // Cross-gym route mismatch: JWT is scoped to gym A, request path targets gym B.
        // Reject so an owner who has /select-gym'd into one gym cannot read or mutate
        // another gym's data by walking URLs.
        if (claim.ForbidsRouteGym(request))
        {
            await WriteErrorAsync(request.Context, CrossGymForbidden(claim.GymId, request.RouteGymId!.Value));
            return ResolutionOutcome.Rejected;
        }

        // Schema prefix is supplied as a JWT claim by IdentityJwtTokenService once
        // the gym is selected — avoids a per-request lookup against gyms_registry.
        var prefix = request.User.FindFirstValue("schemaPrefix") ?? string.Empty;
        request.Accessor.Set(claim.GymId, prefix, claim.Scope.IsOwnerScope);
        return ResolutionOutcome.Continue;
    }

    /// <summary>
    /// Owner without a selected-gym JWT. If the request names a gym (gymId in path, or X-Gym-Id),
    /// resolve the schema from the registry after verifying ownership. Lets owner UIs
    /// address gyms by URL without forcing a select-gym round-trip per gym switch.
    /// </summary>
    private static async Task ResolveOwnerAsync(TenantRequest request)
    {
        var ownedGym = await FindOwnedGymAsync(request);

        // Owner does not own this gym, gym not in registry, or a non-gym-scoped owner
        // request (e.g., chooser flow): leave unresolved so the gym-scoped guard returns
        // 404 instead of leaking SQL.
        if (ownedGym is null)
            request.Accessor.Set(null, string.Empty, true);
        else
            request.Accessor.Set(ownedGym.GymId, ownedGym.SchemaPrefix, isOwnerScope: true);
    }

    private static async Task<GymRegistration?> FindOwnedGymAsync(TenantRequest request)
    {
        var owner = OwnerIdentity.From(request.User);
        if (!request.NamedGymId.HasValue || !owner.IsKnown)
            return null;

        var registry = request.Registry;
        if (registry is null)
            return null;

        var reg = await registry.FindAsync(request.NamedGymId.Value, request.Aborted);
        return reg is not null && owner.Owns(reg) ? reg : null;
    }

    /// <summary>
    /// Ids an owner principal can be matched against <see cref="GymRegistration.OwnerId"/>.
    /// Registry.OwnerId may be either the User.Id (admin-created gyms via /admin/owners flow)
    /// OR the Owner aggregate Id (legacy bootstrap migration). Accept both.
    /// </summary>
    private readonly record struct OwnerIdentity(Guid OwnerAggregateId, Guid OwnerUserId)
    {
        public bool IsKnown => OwnerAggregateId != Guid.Empty || OwnerUserId != Guid.Empty;

        public bool Owns(GymRegistration reg) => reg.OwnerId == OwnerAggregateId || reg.OwnerId == OwnerUserId;

        public static OwnerIdentity From(ClaimsPrincipal user)
        {
            // Default JwtBearer mapping rewrites "sub" → ClaimTypes.NameIdentifier;
            // try both for resilience.
            var subClaim = user.FindFirstValue(ClaimTypes.NameIdentifier) ?? user.FindFirstValue("sub");
            Guid.TryParse(user.FindFirstValue("ownerId"), out var ownerAggregateId);
            Guid.TryParse(subClaim, out var ownerUserId);
            return new OwnerIdentity(ownerAggregateId, ownerUserId);
        }
    }

    /// <summary>
    /// Platform admin has no gym claim. If the route is gym-scoped, prefer that gym so
    /// queries hit the right schema; so does an endpoint made for the gym's page of the admin site
    /// (NamedGymMetadata) with the gym it names. Endpoints on what all gyms share (SharedCatalogMetadata)
    /// stay without a gym. Otherwise default to the first active gym so admin endpoints can
    /// still resolve a schema in Hard mode.
    /// </summary>
    private static async Task ResolvePlatformAdminAsync(TenantRequest request)
    {
        if (request.UsesSharedCatalog)
            return;

        var registry = request.Registry;
        if (registry is null)
            return;

        if (request.GymAskedByPlatform is { } asked)
            SetAdminGym(request, await registry.FindAsync(asked, request.Aborted));

        if (!request.Accessor.IsResolved)
            SetAdminGym(request, await FindFirstActiveGymAsync(registry, request.Aborted));
    }

    private static async Task<GymRegistration?> FindFirstActiveGymAsync(
        IGymRegistry registry,
        CancellationToken cancellationToken)
    {
        var actives = await registry.GetActiveAsync(cancellationToken);
        return actives.OrderBy(g => g.SequentialNumber).FirstOrDefault();
    }

    private static void SetAdminGym(TenantRequest request, GymRegistration? reg)
    {
        if (reg is not null)
            request.Accessor.Set(reg.GymId, reg.SchemaPrefix, isOwnerScope: false);
    }

    private static Guid? TryGetRouteGymId(HttpContext context)
    {
        var routeValue = context.GetRouteValue("gymId");
        if (routeValue is not null && Guid.TryParse(routeValue.ToString(), out var fromRoute))
            return fromRoute;
        return null;
    }

    private sealed record ErrorResponse(int StatusCode, string Code, string Message);

    private static readonly ErrorResponse NoGym = new(
        StatusCodes.Status403Forbidden,
        "GYM_CONTEXT_REQUIRED",
        "You are not signed in to a gym.");

    private static ErrorResponse CrossGymForbidden(Guid jwtGymId, Guid routeGymId) => new(
        StatusCodes.Status403Forbidden,
        "AUTH.CROSS_GYM_FORBIDDEN",
        $"JWT is scoped to gym '{jwtGymId}'; request targets gym '{routeGymId}'. Call /api/v1/identity/select-gym to switch gyms.");

    private static ErrorResponse GymNotFound(Guid gymId) => new(
        StatusCodes.Status404NotFound,
        "GYM_NOT_FOUND",
        $"Gym '{gymId}' not found or not accessible to the current principal.");

    private static async Task WriteErrorAsync(HttpContext context, ErrorResponse error)
    {
        context.Response.StatusCode = error.StatusCode;
        context.Response.ContentType = "application/json; charset=utf-8";
        var payload = new
        {
            data = (object?)null,
            errors = new[]
            {
                new
                {
                    code = error.Code,
                    message = error.Message,
                    meta = (object?)null,
                },
            },
            meta = (object?)null,
        };
        await context.Response.WriteAsync(JsonSerializer.Serialize(payload, ErrorJsonOptions));
    }
}
