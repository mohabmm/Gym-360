using GymApp.Modules.Progress.Domain.Entities;
using GymApp.Modules.Progress.Domain.Enums;

namespace GymApp.Modules.Progress.Domain.Repositories;

public interface ISuccessStoryRepository
{
    Task<SuccessStory?> GetByIdAsync(Guid id, CancellationToken cancellationToken = default);

    Task<IReadOnlyList<SuccessStory>> GetByUserAsync(Guid userId, Guid gymId, CancellationToken cancellationToken = default);

    /// <summary>Read-only: stories at the gym in one status, newest first.</summary>
    Task<IReadOnlyList<SuccessStory>> GetByStatusAsync(Guid gymId, SuccessStoryStatus status, int take, CancellationToken cancellationToken = default);

    Task<IReadOnlyList<SuccessStory>> GetUsingPhotoAsync(Guid photoId, CancellationToken cancellationToken = default);

    Task AddAsync(SuccessStory story, CancellationToken cancellationToken = default);
}
