using GymApp.Modules.Scheduling.Domain.Entities;

namespace GymApp.Modules.Scheduling.Domain.Repositories;

/// <summary>pt.voice_session_log: one voice report per session.</summary>
public interface ISessionVoiceNoteRepository
{
    Task<SessionVoiceNote?> GetBySessionAsync(Guid sessionId, CancellationToken cancellationToken = default);

    Task AddAsync(SessionVoiceNote note, CancellationToken cancellationToken = default);

    /// <summary>Reads the report again, in case the coach changed it since it was loaded.</summary>
    Task ReloadAsync(SessionVoiceNote note, CancellationToken cancellationToken = default);

    /// <summary>Reports waiting for speech to text, oldest first.</summary>
    Task<IReadOnlyList<SessionVoiceNote>> GetPendingAsync(int take, CancellationToken cancellationToken = default);
}
