using GymApp.Common.Application.Abstractions;
using GymApp.Common.Application.Media;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Progress.Domain;
using GymApp.Modules.Progress.Domain.Repositories;
using GymApp.Modules.Progress.Application.Abstractions;

namespace GymApp.Modules.Progress.Application.Commands.DeleteProgressPhoto;

internal sealed class DeleteProgressPhotoCommandHandler : ICommandHandler<DeleteProgressPhotoCommand>
{
    private readonly IProgressPhotoRepository _repository;
    private readonly IProgressUnitOfWork _unitOfWork;
    private readonly ISuccessStoryRepository _stories;
    private readonly IMediaStorage _media;
    private readonly IDateTimeProvider _clock;

    public DeleteProgressPhotoCommandHandler(
        IProgressPhotoRepository repository,
        IProgressUnitOfWork unitOfWork,
        ISuccessStoryRepository stories,
        IMediaStorage media,
        IDateTimeProvider clock)
    {
        _repository = repository;
        _unitOfWork = unitOfWork;
        _stories = stories;
        _media = media;
        _clock = clock;
    }

    public async Task<Result> Handle(DeleteProgressPhotoCommand request, CancellationToken cancellationToken)
    {
        var photo = await _repository.GetByIdAsync(request.PhotoId, cancellationToken);

        if (photo is null)
        {
            return Result.Failure(ProgressErrors.PhotoNotFound);
        }

        if (photo.UserId != request.UserId)
        {
            return Result.Failure(ProgressErrors.PhotoNotFound);
        }

        // A story can't outlive one of its photos (pt.success_stories): withdraw it.
        foreach (var story in await _stories.GetUsingPhotoAsync(photo.Id, cancellationToken))
            story.Withdraw(_clock.UtcNow);

        _repository.Delete(photo);
        await _unitOfWork.SaveChangesAsync(cancellationToken);

        if (photo.StorageKey is { } key)
            await _media.DeleteAsync(key, cancellationToken);

        return Result.Success();
    }
}
