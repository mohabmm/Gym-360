using GymApp.Common.Application.Messaging;
using GymApp.Modules.Billing.Application.IntegrationEvents;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Application.Tenancy;
using GymApp.Common.Infrastructure.Tenancy;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Infrastructure.Data;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;
using Quartz;

namespace GymApp.Modules.Billing.Infrastructure.Jobs;

/// <summary>
/// Background job that expires session packages whose ExpiresAt date has passed
/// and whose status is still Active. Runs daily.
/// Without this job, members could continue booking sessions on technically-expired packages.
///
/// Tenancy-aware: in Hard mode, iterates gyms_registry and processes each gym's
/// expired packages inside its own tenant scope.
/// </summary>
[DisallowConcurrentExecution]
internal sealed class ProcessExpiredSessionPackagesJob : IJob
{
    private readonly IServiceScopeFactory _scopeFactory;
    private readonly TenancyOptions _tenancyOptions;
    private readonly ILogger<ProcessExpiredSessionPackagesJob> _logger;

    public ProcessExpiredSessionPackagesJob(
        IServiceScopeFactory scopeFactory,
        IOptions<TenancyOptions> tenancyOptions,
        ILogger<ProcessExpiredSessionPackagesJob> logger)
    {
        _scopeFactory = scopeFactory;
        _tenancyOptions = tenancyOptions.Value;
        _logger = logger;
    }

    public async Task Execute(IJobExecutionContext context)
    {
        var ct = context.CancellationToken;

        if (_tenancyOptions.Mode == TenancyMode.Hard)
        {
            using var registryScope = _scopeFactory.CreateScope();
            var registry = registryScope.ServiceProvider.GetRequiredService<IGymRegistry>();
            var gyms = await registry.GetActiveAsync(ct);

            foreach (var gym in gyms)
                await TryProcessAsync(gym, ct);
        }
        else
        {
            await ProcessAsync(null, ct);
        }
    }

    /// <summary>One gym failing never stops the others.</summary>
    private async Task TryProcessAsync(GymRegistration gym, CancellationToken ct)
    {
        try
        {
            await ProcessAsync(gym, ct);
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            _logger.LogError(ex, "ProcessExpiredSessionPackagesJob[{Prefix}]: failed.", gym.SchemaPrefix);
        }
    }

    private async Task ProcessAsync(GymRegistration? gym, CancellationToken ct)
    {
        using var scope = _scopeFactory.CreateScope();
        var sp = scope.ServiceProvider;

        if (gym is not null)
            sp.GetRequiredService<ITenantContextAccessor>().Set(gym.GymId, gym.SchemaPrefix, isOwnerScope: false);

        var dbContext = sp.GetRequiredService<BillingDbContext>();
        var expiredPackages = await FindExpiredAsync(dbContext, sp.GetRequiredService<IFeatureFlagService>(), ct);
        var events = sp.GetRequiredService<IIntegrationEventPublisher>();
        var prefix = gym?.SchemaPrefix ?? "soft";

        foreach (var package in expiredPackages)
        {
            package.Expire();
            PackageClosedPublisher.EnqueueIfClosed(events, package);
            _logger.LogInformation(
                "ProcessExpiredSessionPackagesJob[{Prefix}]: Session package {PackageId} for member {MemberId} expired.",
                prefix, package.Id, package.MemberId);
        }

        if (expiredPackages.Count > 0)
            await dbContext.SaveChangesAsync(ct);

        _logger.LogInformation(
            "ProcessExpiredSessionPackagesJob[{Prefix}]: Completed. Packages expired: {Count}.",
            prefix, expiredPackages.Count);
    }

    /// <summary>
    /// Active packages past their expiry date in gyms that have pt.auto_expiry on. The setting is
    /// per gym and default OFF: while it is off, sessions never expire automatically for that gym.
    /// </summary>
    private static async Task<List<SessionPackage>> FindExpiredAsync(
        BillingDbContext dbContext, IFeatureFlagService flags, CancellationToken ct)
    {
        var now = DateTime.UtcNow;
        var candidates = await dbContext.SessionPackages
            .Where(p => p.Status == PackageStatus.Active
                        && p.ExpiresAt != null
                        && p.ExpiresAt < now)
            .ToListAsync(ct);

        var expired = new List<SessionPackage>();
        foreach (var gymPackages in candidates.GroupBy(p => p.GymId))
        {
            if (await flags.IsEnabledAsync(gymPackages.Key, FeatureKeys.PtAutoExpiry, ct))
                expired.AddRange(gymPackages);
        }

        return expired;
    }
}
