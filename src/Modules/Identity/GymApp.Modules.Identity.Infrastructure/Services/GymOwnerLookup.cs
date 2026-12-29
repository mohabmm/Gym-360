using GymApp.Common.Application.Tenancy;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Infrastructure.Persistence;
using GymApp.Modules.Identity.Shared;
using Microsoft.EntityFrameworkCore;

namespace GymApp.Modules.Identity.Infrastructure.Services;

internal sealed class GymOwnerLookup : IGymOwnerLookup
{
    private readonly IGymRegistry _gyms;
    private readonly IdentityDbContext _dbContext;

    public GymOwnerLookup(IGymRegistry gyms, IdentityDbContext dbContext)
    {
        _gyms = gyms;
        _dbContext = dbContext;
    }

    // The registry keeps the owner's record or, for gyms opened by the platform's team, the account itself.
    public async Task<Guid?> FindOwnerAsync(Guid gymId, CancellationToken cancellationToken = default)
    {
        var gym = await _gyms.FindAsync(gymId, cancellationToken);
        if (gym is null)
            return null;

        return await _dbContext.Users
            .AsNoTracking()
            .Where(u => u.Role == UserRole.GymOwner && u.Status == UserStatus.Active
                && (u.OwnerId == gym.OwnerId || u.Id == gym.OwnerId))
            .Select(u => (Guid?)u.Id)
            .FirstOrDefaultAsync(cancellationToken);
    }
}
