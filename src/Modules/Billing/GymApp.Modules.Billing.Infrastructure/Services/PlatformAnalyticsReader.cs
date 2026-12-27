using System.Data.Common;
using GymApp.Common.Application.Tenancy;
using GymApp.Modules.Billing.Application.Abstractions;
using GymApp.Modules.Billing.Application.DTOs;
using GymApp.Modules.Billing.Application.Queries.Analytics;
using GymApp.Modules.Billing.Infrastructure.Data;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;

namespace GymApp.Modules.Billing.Infrastructure.Services;

// Builds admin-dashboard analytics by adding up every gym's own Billing schema and gym row.
// Deliberately conservative: we compute what we have authoritative data for (gyms by status/city,
// people, plan distribution, MRR from active subscriptions) and return empty arrays for series we
// cannot derive yet (per-month member growth, feature usage, cohort retention). The frontend
// handles empty arrays gracefully. Plan names and prices come from the shared plan catalog.
internal sealed class PlatformAnalyticsReader : IPlatformAnalyticsReader
{
    private const int TopCities = 10;

    private readonly BillingDbContext _catalog;
    private readonly ITenantFanOut _gyms;
    private readonly ILogger<PlatformAnalyticsReader> _logger;

    public PlatformAnalyticsReader(BillingDbContext catalog, ITenantFanOut gyms, ILogger<PlatformAnalyticsReader> logger)
    {
        _catalog = catalog;
        _gyms = gyms;
        _logger = logger;
    }

    private sealed record GymFacts(string Status, string? City, DateTime CreatedAt, int Members, int Trainers);

    private sealed record SubscriptionFacts(Guid PlanId, bool IsActive);

    private sealed record PlanFacts(Guid Id, string Code, string Name, decimal MonthlyPrice);

    public async Task<PlatformAnalyticsDto> GetPlatformAnalyticsAsync(CancellationToken cancellationToken)
    {
        var gyms = await FromEveryGymAsync(
            billing => billing.GymSummaries.Select(g =>
                new GymFacts(g.StatusText, g.City, g.CreatedAt, g.MemberIds.Count, g.TrainerIds.Count)),
            cancellationToken);
        var subscriptions = await SubscriptionsAsync(cancellationToken);
        var gymsPerPlan = subscriptions.Where(s => s.IsActive).GroupBy(s => s.PlanId)
            .ToDictionary(g => g.Key, g => g.Count());
        var plans = await _catalog.SubscriptionPlans
            .AsNoTracking()
            .Select(p => new PlanFacts(p.Id, p.Code, p.Name, p.MonthlyPriceEgp))
            .ToListAsync(cancellationToken);

        var kpis = new PlatformKpisDto(
            TotalGyms: gyms.Count,
            TotalMembers: gyms.Sum(g => g.Members),
            TotalTrainers: gyms.Sum(g => g.Trainers),
            Mrr: plans.Sum(p => p.MonthlyPrice * gymsPerPlan.GetValueOrDefault(p.Id)),
            MrrChange: 0m,
            ActiveGymsChange: 0m,
            MemberGrowthRate: 0m,
            TrainerGrowthRate: 0m);

        // Build a rough 6-month gym growth series from creation timestamps so the chart has
        // something meaningful. Revenue/member series remain empty until Payments history
        // aggregation lands.
        var gymGrowth = GymGrowth.Build(gyms.Select(g => g.CreatedAt).ToList(), DateTime.UtcNow);

        return new PlatformAnalyticsDto(
            Kpis: kpis,
            RevenueTrend: new List<TimeSeriesPointDto>(),
            GymGrowth: gymGrowth,
            MemberGrowth: new List<TimeSeriesPointDto>(),
            PlanDistribution: DistributionOf(plans, gymsPerPlan),
            CityRevenue: CitiesOf(gyms),
            FeatureUsage: new List<FeatureUsageDto>(),
            AtRiskGyms: new List<AtRiskGymDto>());
    }

    public async Task<ChurnAnalyticsDto> GetChurnAnalyticsAsync(CancellationToken cancellationToken)
    {
        var subscriptions = await SubscriptionsAsync(cancellationToken);

        var metrics = new ChurnMetricsDto(
            ChurnRate: Percentage(subscriptions.Count(s => !s.IsActive), subscriptions.Count),
            ChurnRateChange: 0m,
            AtRiskCount: 0,
            AtRiskChange: 0,
            AvgLifetimeValue: 0m,
            LifetimeValueChange: 0m);

        return new ChurnAnalyticsDto(
            Metrics: metrics,
            ChurnByPlan: new List<ChurnByPlanDto>(),
            ChurnOverTime: new List<TimeSeriesPointDto>(),
            AtRiskGyms: new List<AtRiskGymDto>(),
            CohortData: new List<CohortRowDto>());
    }

    private Task<List<SubscriptionFacts>> SubscriptionsAsync(CancellationToken cancellationToken) =>
        FromEveryGymAsync(
            billing => billing.GymSubscriptions.Select(s => new SubscriptionFacts(s.PlanId, s.IsActive)),
            cancellationToken);

    /// <summary>The query's rows from every gym together. A gym that can't be read is left out, not fatal.</summary>
    private async Task<List<T>> FromEveryGymAsync<T>(
        Func<BillingDbContext, IQueryable<T>> query, CancellationToken cancellationToken)
    {
        var rows = new List<T>();
        await _gyms.ForEachTenantAsync(async (services, ct) =>
        {
            try
            {
                rows.AddRange(await query(services.GetRequiredService<BillingDbContext>()).ToListAsync(ct));
            }
            catch (DbException ex)
            {
                _logger.LogError(ex, "Platform analytics: a gym could not be read and is left out");
            }
        }, cancellationToken);
        return rows;
    }

    private static List<PlanDistributionDto> DistributionOf(List<PlanFacts> plans, IReadOnlyDictionary<Guid, int> gymsPerPlan)
    {
        var total = gymsPerPlan.Values.Sum();
        return plans
            .Select(p => (Plan: p, Gyms: gymsPerPlan.GetValueOrDefault(p.Id)))
            .Select(x => new PlanDistributionDto(x.Plan.Name, x.Gyms, Percentage(x.Gyms, total), ColorFor(x.Plan.Code)))
            .ToList();
    }

    private static List<CityRevenueDto> CitiesOf(List<GymFacts> gyms) =>
        gyms.Where(g => string.Equals(g.Status, "Active", StringComparison.OrdinalIgnoreCase)
                && !string.IsNullOrWhiteSpace(g.City))
            .GroupBy(g => g.City!)
            .Select(g => new CityRevenueDto(City: g.Key, Revenue: 0m, GymCount: g.Count()))
            .OrderByDescending(c => c.GymCount)
            .Take(TopCities)
            .ToList();

    private static decimal Percentage(int part, int total) =>
        total == 0 ? 0m : Math.Round(100m * part / total, 2);

    private static string ColorFor(string code) => code?.ToLowerInvariant() switch
    {
        var c when c != null && c.Contains("free") => "#6b7280",
        var c when c != null && c.Contains("starter") => "#10b981",
        var c when c != null && c.Contains("pro") => "#3b82f6",
        var c when c != null && (c.Contains("business") || c.Contains("enterprise")) => "#8b5cf6",
        _ => "#94a3b8",
    };
}
