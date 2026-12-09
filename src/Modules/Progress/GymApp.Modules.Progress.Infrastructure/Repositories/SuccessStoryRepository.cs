using GymApp.Modules.Progress.Domain.Entities;
using GymApp.Modules.Progress.Domain.Enums;
using GymApp.Modules.Progress.Domain.Repositories;
using GymApp.Modules.Progress.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace GymApp.Modules.Progress.Infrastructure.Repositories;

internal sealed class SuccessStoryRepository : ISuccessStoryRepository
{
    private readonly ProgressDbContext _db;

    public SuccessStoryRepository(ProgressDbContext db) => _db = db;

    public Task<SuccessStory?> GetByIdAsync(Guid id, CancellationToken cancellationToken = default) =>
        _db.SuccessStories.FirstOrDefaultAsync(s => s.Id == id, cancellationToken);

    public async Task<IReadOnlyList<SuccessStory>> GetByUserAsync(Guid userId, Guid gymId, CancellationToken cancellationToken = default) =>
        await _db.SuccessStories
            .Where(s => s.UserId == userId && s.GymId == gymId)
            .OrderByDescending(s => s.CreatedAt)
            .ToListAsync(cancellationToken);

    public async Task<IReadOnlyList<SuccessStory>> GetByStatusAsync(
        Guid gymId, SuccessStoryStatus status, int take, CancellationToken cancellationToken = default) =>
        await _db.SuccessStories
            .AsNoTracking()
            .Where(s => s.GymId == gymId && s.Status == status)
            .OrderByDescending(s => s.CreatedAt)
            .Take(take)
            .ToListAsync(cancellationToken);

    public async Task<IReadOnlyList<SuccessStory>> GetUsingPhotoAsync(Guid photoId, CancellationToken cancellationToken = default) =>
        await _db.SuccessStories
            .Where(s => s.BeforePhotoId == photoId || s.AfterPhotoId == photoId)
            .ToListAsync(cancellationToken);

    public async Task AddAsync(SuccessStory story, CancellationToken cancellationToken = default) =>
        await _db.SuccessStories.AddAsync(story, cancellationToken);
}
