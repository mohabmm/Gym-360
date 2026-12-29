using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Infrastructure.Persistence;
using GymApp.Modules.Identity.Shared;
using Microsoft.EntityFrameworkCore;

namespace GymApp.Modules.Identity.Infrastructure.Services;

internal sealed class FormerGymLookup : IFormerGymLookup
{
    private readonly IdentityDbContext _dbContext;

    public FormerGymLookup(IdentityDbContext dbContext) => _dbContext = dbContext;

    public async Task<Guid?> OfMemberAsync(Guid userId, CancellationToken cancellationToken = default) =>
        await _dbContext.Users
            .AsNoTracking()
            .Where(u => u.Id == userId)
            .SelectMany(u => u.GymMemberships)
            .Where(m => m.Role == UserRole.Trainee)
            .OrderByDescending(m => m.IsActive)
            .ThenByDescending(m => m.JoinedAt)
            .Select(m => (Guid?)m.GymId)
            .FirstOrDefaultAsync(cancellationToken);
}
