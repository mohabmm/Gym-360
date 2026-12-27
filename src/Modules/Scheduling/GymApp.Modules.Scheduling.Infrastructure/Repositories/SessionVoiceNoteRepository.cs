using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.Enums;
using GymApp.Modules.Scheduling.Domain.Repositories;
using GymApp.Modules.Scheduling.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace GymApp.Modules.Scheduling.Infrastructure.Repositories;

internal sealed class SessionVoiceNoteRepository : ISessionVoiceNoteRepository
{
    private readonly SchedulingDbContext _dbContext;

    public SessionVoiceNoteRepository(SchedulingDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public Task<SessionVoiceNote?> GetBySessionAsync(Guid sessionId, CancellationToken cancellationToken = default) =>
        _dbContext.SessionVoiceNotes.FirstOrDefaultAsync(n => n.SessionId == sessionId, cancellationToken);

    public async Task AddAsync(SessionVoiceNote note, CancellationToken cancellationToken = default) =>
        await _dbContext.SessionVoiceNotes.AddAsync(note, cancellationToken);

    public Task ReloadAsync(SessionVoiceNote note, CancellationToken cancellationToken = default) =>
        _dbContext.Entry(note).ReloadAsync(cancellationToken);

    public async Task<IReadOnlyList<SessionVoiceNote>> GetPendingAsync(int take, CancellationToken cancellationToken = default) =>
        await _dbContext.SessionVoiceNotes
            .Where(n => n.TranscriptStatus == VoiceTranscriptStatus.Pending)
            .OrderBy(n => n.UpdatedAt ?? n.CreatedAt)
            .Take(take)
            .ToListAsync(cancellationToken);
}
