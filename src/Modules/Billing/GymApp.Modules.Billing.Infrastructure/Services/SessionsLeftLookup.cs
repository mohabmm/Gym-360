using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Infrastructure.Data;
using GymApp.Modules.Billing.Shared;
using Microsoft.EntityFrameworkCore;

namespace GymApp.Modules.Billing.Infrastructure.Services;

internal sealed class SessionsLeftLookup : ISessionsLeftLookup
{
    private readonly BillingDbContext _dbContext;

    public SessionsLeftLookup(BillingDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<IReadOnlyList<SessionsLeft>> GetAsync(
        Guid gymId, Guid memberId, CancellationToken cancellationToken = default) =>
        await _dbContext.SessionPackages
            .AsNoTracking()
            .Where(p => p.GymId == gymId && p.MemberId == memberId && p.Status == PackageStatus.Active && p.RemainingSessions > 0)
            .Select(p => new SessionsLeft(p.TrainerId, p.RemainingSessions, p.IsTrial))
            .ToListAsync(cancellationToken);
}
