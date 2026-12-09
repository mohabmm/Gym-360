using GymApp.Common.Application.Abstractions;
using GymApp.Common.Application.Media;
using GymApp.Modules.Progress.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace GymApp.Modules.Progress.Infrastructure.Services;

/// <summary>Deletes all of the user's body metrics, progress photos (and their image files), streaks, goals and success stories.</summary>
internal sealed class ProgressUserDataEraser : IUserDataEraser
{
    private readonly ProgressDbContext _db;
    private readonly IMediaStorage _media;

    public ProgressUserDataEraser(ProgressDbContext db, IMediaStorage media)
    {
        _db = db;
        _media = media;
    }

    public string ModuleName => "Progress";

    public async Task<int> EraseAsync(Guid userId, CancellationToken cancellationToken = default)
    {
        var count = 0;
        var files = await _db.ProgressPhotos
            .Where(p => p.UserId == userId && p.StorageKey != null)
            .Select(p => p.StorageKey!)
            .ToListAsync(cancellationToken);
        count += await _db.SuccessStories.Where(s => s.UserId == userId).ExecuteDeleteAsync(cancellationToken);
        count += await _db.BodyMetricEntries.Where(e => e.UserId == userId).ExecuteDeleteAsync(cancellationToken);
        count += await _db.ProgressPhotos.Where(p => p.UserId == userId).ExecuteDeleteAsync(cancellationToken);
        count += await _db.Streaks.Where(s => s.UserId == userId).ExecuteDeleteAsync(cancellationToken);
        count += await _db.ProgressGoals.Where(g => g.UserId == userId).ExecuteDeleteAsync(cancellationToken);
        foreach (var key in files)
            await _media.DeleteAsync(key, cancellationToken);
        return count;
    }
}
