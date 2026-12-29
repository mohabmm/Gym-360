using GymApp.Modules.Gyms.Shared;
using GymApp.Modules.Identity.Shared;
using GymApp.Modules.Gyms.Domain.Enums;
using GymApp.Modules.Gyms.Infrastructure.Data;
using Microsoft.EntityFrameworkCore;
using GymApp.Modules.Gyms.Domain.ValueObjects;

namespace GymApp.Modules.Gyms.Infrastructure.Services;

internal sealed class GymMembershipChecker : IGymMembershipChecker
{
    private readonly GymsDbContext _dbContext;
    private readonly IUserProfileLookup _people;

    public GymMembershipChecker(GymsDbContext dbContext, IUserProfileLookup people)
    {
        _dbContext = dbContext;
        _people = people;
    }

    public async Task<bool> IsActiveMemberAsync(
        Guid gymId,
        Guid userId,
        CancellationToken cancellationToken = default)
    {
        var gym = await _dbContext.Gyms
            .AsNoTracking()
            .FirstOrDefaultAsync(g => g.Id == gymId, cancellationToken);
        if (gym is null || !gym.MemberIds.Contains(new MemberId(userId)))
            return false;

        return await _people.GetProfileAsync(userId, cancellationToken) is not { IsDeleted: true };
    }

    public async Task<bool> IsGymSuspendedAsync(
        Guid gymId,
        CancellationToken cancellationToken = default)
    {
        var status = await _dbContext.Gyms
            .AsNoTracking()
            .Where(g => g.Id == gymId)
            .Select(g => (GymStatus?)g.Status)
            .FirstOrDefaultAsync(cancellationToken);

        // A gym suspended for 30 days is terminated: it closes for good, its members don't get back in.
        return status is GymStatus.Suspended or GymStatus.Terminated;
    }

    public async Task<bool> IsMemberFrozenAsync(
        Guid gymId,
        Guid memberId,
        CancellationToken cancellationToken = default)
    {
        return await _dbContext.GymMembers
            .AsNoTracking()
            .AnyAsync(m => m.GymId == gymId && m.MemberId == memberId && m.IsFrozen, cancellationToken);
    }

    public async Task<IReadOnlyList<Guid>> GetMemberIdsAsync(
        Guid gymId,
        CancellationToken cancellationToken = default)
    {
        var listed = await GetListedMemberIdsAsync(gymId, cancellationToken);
        var deleted = await _people.FilterProfileIdsAsync(listed, null, ProfileStatuses.Deleted, cancellationToken);
        return deleted.Count == 0 ? listed : listed.Except(deleted).ToArray();
    }

    public async Task<IReadOnlyList<Guid>> GetListedMemberIdsAsync(
        Guid gymId,
        CancellationToken cancellationToken = default)
    {
        var gym = await _dbContext.Gyms
            .AsNoTracking()
            .FirstOrDefaultAsync(g => g.Id == gymId, cancellationToken);

        return gym is null ? Array.Empty<Guid>() : gym.MemberIds.Select(id => id.Value).ToArray();
    }

    public async Task<IReadOnlyList<Guid>> GetTrainerIdsAsync(
        Guid gymId,
        CancellationToken cancellationToken = default)
    {
        var gym = await _dbContext.Gyms
            .AsNoTracking()
            .FirstOrDefaultAsync(g => g.Id == gymId, cancellationToken);

        return gym is null ? Array.Empty<Guid>() : gym.TrainerIds.Select(id => id.Value).ToArray();
    }
}
