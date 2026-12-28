using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Infrastructure.Data;
using GymApp.Modules.Gyms.Shared;
using Microsoft.EntityFrameworkCore;

namespace GymApp.Modules.Billing.Infrastructure.Services;

internal sealed class TrainerAssignmentLookup : ITrainerAssignmentLookup
{
    private readonly BillingDbContext _dbContext;
    private readonly IGymMembershipChecker _gym;

    public TrainerAssignmentLookup(BillingDbContext dbContext, IGymMembershipChecker gym)
    {
        _dbContext = dbContext;
        _gym = gym;
    }

    public async Task<IReadOnlyDictionary<Guid, Guid>> GetAssignedTrainersAsync(
        Guid memberId,
        IEnumerable<Guid> gymIds,
        CancellationToken cancellationToken = default)
    {
        var gymList = gymIds.Distinct().ToList();
        if (gymList.Count == 0)
            return new Dictionary<Guid, Guid>();

        var rows = await _dbContext.SessionPackages
            .AsNoTracking()
            .Where(p => p.MemberId == memberId
                        && gymList.Contains(p.GymId)
                        && p.Status == PackageStatus.Active)
            .GroupBy(p => p.GymId)
            .Select(g => new
            {
                GymId = g.Key,
                TrainerId = g.OrderByDescending(p => p.CreatedAt)
                             .Select(p => p.TrainerId)
                             .First()
            })
            .ToListAsync(cancellationToken);

        return rows.ToDictionary(r => r.GymId, r => r.TrainerId);
    }

    public async Task<IReadOnlyList<Guid>> GetClientsForTrainerAsync(
        Guid trainerId,
        Guid gymId,
        CancellationToken cancellationToken = default)
    {
        var onPackages = await _dbContext.SessionPackages
            .AsNoTracking()
            .Where(p => p.TrainerId == trainerId
                        && p.GymId == gymId
                        && p.Status == PackageStatus.Active)
            .Select(p => p.MemberId)
            .Distinct()
            .ToListAsync(cancellationToken);

        return onPackages.Intersect(await _gym.GetMemberIdsAsync(gymId, cancellationToken)).ToList();
    }

    public async Task<IReadOnlyDictionary<Guid, int>> CountClientsByTrainerAsync(
        Guid gymId,
        CancellationToken cancellationToken = default)
    {
        var pairs = await _dbContext.SessionPackages
            .AsNoTracking()
            .Where(p => p.GymId == gymId && p.Status == PackageStatus.Active)
            .Select(p => new { p.TrainerId, p.MemberId })
            .Distinct()
            .ToListAsync(cancellationToken);
        var members = (await _gym.GetMemberIdsAsync(gymId, cancellationToken)).ToHashSet();

        return pairs
            .Where(p => members.Contains(p.MemberId))
            .GroupBy(p => p.TrainerId)
            .ToDictionary(g => g.Key, g => g.Count());
    }

    public Task<bool> IsClientOfTrainerAsync(
        Guid trainerId,
        Guid gymId,
        Guid memberId,
        CancellationToken cancellationToken = default) =>
        _dbContext.SessionPackages
            .AsNoTracking()
            .AnyAsync(p => p.TrainerId == trainerId
                           && p.GymId == gymId
                           && p.MemberId == memberId, cancellationToken);
}
