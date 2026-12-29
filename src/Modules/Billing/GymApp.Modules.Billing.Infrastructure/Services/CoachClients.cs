using GymApp.Common.Application.Time;
using GymApp.Modules.Billing.Application.Services;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Infrastructure.Data;
using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Gyms.Shared;
using Microsoft.EntityFrameworkCore;

namespace GymApp.Modules.Billing.Infrastructure.Services;

internal sealed class CoachClients : ICoachClients
{
    private readonly BillingDbContext _dbContext;
    private readonly IGymMembershipChecker _gym;
    private readonly CoachHandover _handover;

    public CoachClients(BillingDbContext dbContext, IGymMembershipChecker gym, CoachHandover handover)
    {
        _dbContext = dbContext;
        _gym = gym;
        _handover = handover;
    }

    public async Task<CoachWork> GetAsync(CoachAtGym coach, CancellationToken cancellationToken = default)
    {
        var left = await _dbContext.SessionPackages
            .AsNoTracking()
            .Where(p => p.GymId == coach.GymId && p.TrainerId == coach.TrainerId && p.Status == PackageStatus.Active)
            .GroupBy(p => p.MemberId)
            .Select(g => new { MemberId = g.Key, Sessions = g.Sum(p => p.RemainingSessions) })
            .ToListAsync(cancellationToken);
        // Someone the gym removed is nobody's client, whatever was left.
        var members = (await _gym.GetMemberIdsAsync(coach.GymId, cancellationToken)).ToHashSet();

        return new CoachWork(
            left.Where(c => members.Contains(c.MemberId)).Select(c => new CoachClient(c.MemberId, c.Sessions)).ToList(),
            await SessionsThisMonthAsync(coach, cancellationToken));
    }

    public async Task HandOverAsync(CoachAtGym from, IReadOnlyCollection<ClientMove> clients, CancellationToken cancellationToken = default)
    {
        if (clients.Count == 0)
            return;

        await _handover.MoveFromAsync(from, clients, cancellationToken);
        await _dbContext.SaveChangesAsync(cancellationToken);
    }

    private async Task<int> SessionsThisMonthAsync(CoachAtGym coach, CancellationToken cancellationToken)
    {
        var since = GymCalendar.StartOfMonthUtc(DateTime.UtcNow);
        var counted = await _dbContext.SessionPackages
            .AsNoTracking()
            .Where(p => p.GymId == coach.GymId)
            .SelectMany(p => p.UsageHistory, (p, u) => new { Coach = u.TrainerId ?? p.SoldByTrainerId ?? p.TrainerId, u.UsedAt, u.UsageType })
            .Where(u => u.Coach == coach.TrainerId && u.UsedAt >= since)
            .GroupBy(u => u.UsageType)
            .Select(g => new { Type = g.Key, Count = g.Count() })
            .ToListAsync(cancellationToken);

        int Of(PackageUsageType type) => counted.Find(c => c.Type == type)?.Count ?? 0;
        return Math.Max(0, Of(PackageUsageType.Completed) - Of(PackageUsageType.Reversed));
    }
}
