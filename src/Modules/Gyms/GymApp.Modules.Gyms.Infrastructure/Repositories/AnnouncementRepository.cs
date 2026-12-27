using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Modules.Gyms.Domain.Repositories;
using GymApp.Modules.Gyms.Infrastructure.Data;
using Microsoft.EntityFrameworkCore;

namespace GymApp.Modules.Gyms.Infrastructure.Repositories;

internal sealed class AnnouncementRepository : IAnnouncementRepository
{
    private readonly GymsDbContext _dbContext;

    public AnnouncementRepository(GymsDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<Announcement?> GetByIdAsync(Guid id, CancellationToken cancellationToken = default)
    {
        return await _dbContext.Announcements
            .FirstOrDefaultAsync(a => a.Id == id, cancellationToken);
    }

    public async Task AddAsync(Announcement announcement, CancellationToken cancellationToken = default)
    {
        await _dbContext.Announcements.AddAsync(announcement, cancellationToken);
    }

    public void Update(Announcement announcement)
    {
        _dbContext.Announcements.Update(announcement);
    }

    public void Remove(Announcement announcement)
    {
        _dbContext.Announcements.Remove(announcement);
    }
}
