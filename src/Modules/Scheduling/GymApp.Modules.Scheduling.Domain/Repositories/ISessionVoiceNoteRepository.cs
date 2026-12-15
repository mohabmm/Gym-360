using GymApp.Modules.Scheduling.Domain.Entities;

namespace GymApp.Modules.Scheduling.Domain.Repositories;

/// <summary>pt.voice_session_log: one voice report per session.</summary>
public interface ISessionVoiceNoteRepository
{
    Task<SessionVoiceNote?> GetBySessionAsync(Guid sessionId, CancellationToken cancellationToken = default);

    Task AddAsync(SessionVoiceNote note, CancellationToken cancellationToken = default);
}
