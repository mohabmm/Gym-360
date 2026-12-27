using System.Linq.Expressions;
using GymApp.Common.Application.Tenancy;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Billing.Infrastructure.Data;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Modules.Billing.Infrastructure.Repositories;

internal sealed class PlanChangeLogRepository : IPlanChangeLogRepository
{
    private readonly BillingDbContext _dbContext;
    private readonly ITenantFanOut _gyms;

    public PlanChangeLogRepository(BillingDbContext dbContext, ITenantFanOut gyms)
    {
        _dbContext = dbContext;
        _gyms = gyms;
    }

    public Task<IReadOnlyList<PlanChangeLog>> GetByGymIdAsync(
        Guid gymId,
        int page,
        int pageSize,
        CancellationToken cancellationToken = default) =>
        PageAsync(pcl => pcl.GymId == gymId, new Page(page, pageSize), cancellationToken);

    public Task<IReadOnlyList<PlanChangeLog>> GetAllAsync(
        int page,
        int pageSize,
        CancellationToken cancellationToken = default) =>
        PageAsync(_ => true, new Page(page, pageSize), cancellationToken);

    private sealed record Page(int Number, int Size);

    /// <summary>
    /// Changes to one gym are logged in that gym's own tables and shared ones beside the catalog,
    /// so a page is cut from the newest rows of all of them together.
    /// </summary>
    private async Task<IReadOnlyList<PlanChangeLog>> PageAsync(
        Expression<Func<PlanChangeLog, bool>> filter, Page page, CancellationToken cancellationToken)
    {
        var newest = new List<PlanChangeLog>();
        async Task AddNewestAsync(BillingDbContext billing) => newest.AddRange(await billing.PlanChangeLogs
            .AsNoTracking()
            .Where(filter)
            .OrderByDescending(pcl => pcl.ChangedAt)
            .Take(page.Number * page.Size)
            .ToListAsync(cancellationToken));

        await AddNewestAsync(_dbContext);
        await _gyms.ForEachTenantAsync(
            (services, _) => AddNewestAsync(services.GetRequiredService<BillingDbContext>()), cancellationToken);

        return newest
            .DistinctBy(pcl => pcl.Id)
            .OrderByDescending(pcl => pcl.ChangedAt)
            .Skip((page.Number - 1) * page.Size)
            .Take(page.Size)
            .ToList();
    }

    public async Task AddAsync(PlanChangeLog log, CancellationToken cancellationToken = default)
    {
        await _dbContext.PlanChangeLogs.AddAsync(log, cancellationToken);
    }
}
