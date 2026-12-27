using GymApp.Common.Application.Abstractions;
using GymApp.Common.Application.Tenancy;
using GymApp.Common.Infrastructure.Tenancy.Provisioning;
using GymApp.Modules.Billing.Application.Abstractions;
using Microsoft.Extensions.Logging;

namespace GymApp.Modules.Billing.Infrastructure.Services;

/// <summary>
/// Copies the shared plan catalog into every gym's own tables (Hard mode) and drops the gym's cached
/// limits. Startup does the same copy, so a gym that fails here catches up at the next restart.
/// </summary>
internal sealed class PlanCatalogPublisher : IPlanCatalogPublisher
{
    private readonly IGymRegistry _registry;
    private readonly ITenantContext _tenant;
    private readonly IGymProvisioningService _provisioning;
    private readonly ICacheService _cache;
    private readonly ILogger<PlanCatalogPublisher> _logger;

    public PlanCatalogPublisher(
        IGymRegistry registry,
        ITenantContext tenant,
        IGymProvisioningService provisioning,
        ICacheService cache,
        ILogger<PlanCatalogPublisher> logger)
    {
        _registry = registry;
        _tenant = tenant;
        _provisioning = provisioning;
        _cache = cache;
        _logger = logger;
    }

    public async Task PublishAsync(CancellationToken cancellationToken = default)
    {
        foreach (var gym in await _registry.GetActiveAsync(cancellationToken))
        {
            try
            {
                if (_tenant.IsHardIsolation)
                    await _provisioning.RehydrateBillingAsync(gym, cancellationToken);
                await _cache.RemoveAsync(GymPlanCache.KeyFor(gym.GymId), cancellationToken);
            }
            catch (Exception ex) when (ex is not OperationCanceledException)
            {
                _logger.LogError(ex, "Plan catalog could not be copied to gym {Prefix}", gym.SchemaPrefix);
            }
        }
    }
}
