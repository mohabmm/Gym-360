using Microsoft.AspNetCore.Builder;

namespace GymApp.Common.Presentation;

/// <summary>
/// Marks an admin endpoint that works on what all gyms share (plans, features, platform numbers)
/// and not on one gym's data. Tenant resolution leaves such a request without a gym, so it reads
/// and writes the shared schema instead of falling back to the first gym's own copy.
/// </summary>
public sealed class SharedCatalogMetadata;

/// <summary>
/// Marks an endpoint that names its gym in X-Gym-Id or ?gymId= and is read from that gym's page of the admin
/// site too: the platform's people then read the gym they opened, and not the first gym there is.
/// </summary>
public sealed class NamedGymMetadata;

public static class SharedCatalogExtensions
{
    public static RouteHandlerBuilder ReadsTheNamedGym(this RouteHandlerBuilder endpoint) =>
        endpoint.WithMetadata(new NamedGymMetadata());

    public static RouteHandlerBuilder UsesSharedCatalog(this RouteHandlerBuilder endpoint) =>
        endpoint.WithMetadata(new SharedCatalogMetadata());
}
