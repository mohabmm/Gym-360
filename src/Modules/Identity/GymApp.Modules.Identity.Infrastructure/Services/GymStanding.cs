using GymApp.Common.Application.Tenancy;
using GymApp.Common.Infrastructure.Tenancy;
using GymApp.Modules.Gyms.Shared;
using GymApp.Modules.Identity.Application.Contracts;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;

namespace GymApp.Modules.Identity.Infrastructure.Services;

/// <summary>
/// Reads "did this gym remove the coach / the member" from the Gyms module at sign-in. /login and
/// /refresh-token carry no selected gym, so the request's tenant context is unresolved: the
/// lookup runs in a fresh DI scope pinned to the gym's schema, the way
/// <see cref="IdentityJwtTokenService"/> reads the staff sub-role.
///
/// When the answer cannot be read (gym missing from the registry, or the lookup fails) the
/// person counts as not removed: a fault here must not lock everyone out of sign-in.
/// </summary>
internal sealed class GymStanding : ICoachGymStanding, IMemberGymStanding
{
    private readonly IGymRegistry _gymRegistry;
    private readonly IServiceScopeFactory _scopeFactory;
    private readonly TenancyOptions _tenancyOptions;
    private readonly ILogger<GymStanding> _logger;

    public GymStanding(
        IGymRegistry gymRegistry,
        IServiceScopeFactory scopeFactory,
        IOptions<TenancyOptions> tenancyOptions,
        ILogger<GymStanding> logger)
    {
        _gymRegistry = gymRegistry;
        _scopeFactory = scopeFactory;
        _tenancyOptions = tenancyOptions.Value;
        _logger = logger;
    }

    Task<bool> ICoachGymStanding.IsRemovedFromGymAsync(Guid gymId, Guid trainerId, CancellationToken cancellationToken) =>
        AskGymAsync<IRemovedTrainerLookup>(
            new GymPerson(gymId, trainerId),
            lookup => lookup.IsRemovedAsync(gymId, trainerId, cancellationToken),
            cancellationToken);

    Task<bool> IMemberGymStanding.IsRemovedFromGymAsync(Guid gymId, Guid memberId, CancellationToken cancellationToken) =>
        AskGymAsync<IRemovedMemberLookup>(
            new GymPerson(gymId, memberId),
            lookup => lookup.IsRemovedAsync(gymId, memberId, cancellationToken),
            cancellationToken);

    private readonly record struct GymPerson(Guid GymId, Guid UserId);

    private async Task<bool> AskGymAsync<TLookup>(
        GymPerson person, Func<TLookup, Task<bool>> isRemoved, CancellationToken cancellationToken)
        where TLookup : notnull
    {
        try
        {
            using var scope = _scopeFactory.CreateScope();
            if (!await PinTenantAsync(scope, person.GymId, cancellationToken))
                return false;

            return await isRemoved(scope.ServiceProvider.GetRequiredService<TLookup>());
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            _logger.LogError(ex,
                "Could not read whether gym {GymId} removed user {UserId}; treating as not removed",
                person.GymId, person.UserId);
            return false;
        }
    }

    // Soft tenancy has one shared schema: nothing to pin. Hard tenancy needs the gym's schema
    // prefix; false when the gym is not in the registry (its data cannot be reached).
    private async Task<bool> PinTenantAsync(IServiceScope scope, Guid gymId, CancellationToken cancellationToken)
    {
        if (_tenancyOptions.Mode != TenancyMode.Hard)
            return true;

        var registration = await _gymRegistry.FindAsync(gymId, cancellationToken);
        if (registration is null || string.IsNullOrEmpty(registration.SchemaPrefix))
            return false;

        scope.ServiceProvider.GetRequiredService<ITenantContextAccessor>()
            .Set(gymId, registration.SchemaPrefix, isOwnerScope: false);
        return true;
    }
}
