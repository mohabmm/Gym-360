using GymApp.Modules.Gyms.Domain.ValueObjects;
using GymApp.Modules.Gyms.Infrastructure.Data;
using GymApp.Modules.Gyms.Shared;
using Microsoft.EntityFrameworkCore;

namespace GymApp.Modules.Gyms.Infrastructure.Services;

/// <summary>
/// Removing a member (DELETE /gyms/{gymId}/members/{memberId}) takes them off the gym's roster
/// and leaves their member-number row in place (adding them back restores the same number).
/// Both are read here: the row proves the gym added them once, the roster says they are gone.
/// </summary>
internal sealed class RemovedMemberLookup : IRemovedMemberLookup
{
    private readonly GymsDbContext _dbContext;

    public RemovedMemberLookup(GymsDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<bool> IsRemovedAsync(Guid gymId, Guid memberId, CancellationToken cancellationToken = default)
    {
        var wasAdded = await _dbContext.GymMembers
            .AsNoTracking()
            .AnyAsync(m => m.GymId == gymId && m.MemberId == memberId, cancellationToken);
        if (!wasAdded)
            return false;

        var gym = await _dbContext.Gyms
            .AsNoTracking()
            .FirstOrDefaultAsync(g => g.Id == gymId, cancellationToken);

        // A gym that cannot be found says nothing about the member: not removed.
        return gym is not null && !gym.MemberIds.Contains(new MemberId(memberId));
    }
}
