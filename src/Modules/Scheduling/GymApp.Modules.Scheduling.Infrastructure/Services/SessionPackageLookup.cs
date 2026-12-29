using GymApp.Modules.Scheduling.Application.Contracts;
using GymApp.Modules.Scheduling.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace GymApp.Modules.Scheduling.Infrastructure.Services;

internal sealed class SessionPackageLookup : ISessionPackageLookup
{
    private readonly SchedulingDbContext _dbContext;

    public SessionPackageLookup(SchedulingDbContext dbContext) => _dbContext = dbContext;

    public async Task<IReadOnlyDictionary<Guid, Guid>> PackagesOfAsync(
        IReadOnlyCollection<Guid> sessionIds, CancellationToken cancellationToken = default)
    {
        if (sessionIds.Count == 0)
            return new Dictionary<Guid, Guid>();

        var counted = await _dbContext.PackageUsages
            .AsNoTracking()
            .Where(u => sessionIds.Contains(u.SessionId))
            .Select(u => new { u.SessionId, u.SessionPackageId })
            .Distinct()
            .ToListAsync(cancellationToken);
        return counted
            .GroupBy(u => u.SessionId)
            .ToDictionary(session => session.Key, session => session.First().SessionPackageId);
    }
}
