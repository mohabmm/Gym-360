using GymApp.Common.Application.Abstractions;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Progress.Application.Abstractions;
using GymApp.Modules.Progress.Domain;
using GymApp.Modules.Progress.Domain.Repositories;
using GymApp.Modules.Progress.IntegrationEvents;

namespace GymApp.Modules.Progress.Application.SuccessStories;

/// <summary>
/// The wrong story was approved, or somebody else is in the picture: it is hidden at once and the
/// member is told. Works with the feature off too, like a member taking theirs back.
/// </summary>
internal sealed class TakeDownSuccessStoryCommandHandler : ICommandHandler<TakeDownSuccessStoryCommand, SuccessStoryDto>
{
    private readonly ISuccessStoryRepository _stories;
    private readonly IDateTimeProvider _clock;
    private readonly IIntegrationEventPublisher _events;
    private readonly IProgressUnitOfWork _unitOfWork;

    public TakeDownSuccessStoryCommandHandler(
        ISuccessStoryRepository stories, IDateTimeProvider clock, IIntegrationEventPublisher events, IProgressUnitOfWork unitOfWork)
    {
        _stories = stories;
        _clock = clock;
        _events = events;
        _unitOfWork = unitOfWork;
    }

    public async Task<Result<SuccessStoryDto>> Handle(TakeDownSuccessStoryCommand request, CancellationToken cancellationToken)
    {
        var story = await _stories.GetByIdAsync(request.StoryId, cancellationToken);
        if (story is null || story.GymId != request.GymId)
            return Result.Failure<SuccessStoryDto>(ProgressErrors.StoryNotFound);

        if (story.TakeDown(request.StaffId, _clock.UtcNow))
        {
            _events.Enqueue(new SuccessStoryTakenDownIntegrationEvent(story.Id, story.GymId, story.UserId, request.Reason));
            await _unitOfWork.SaveChangesAsync(cancellationToken);
        }

        return Result.Success(SuccessStoryMapper.ToDto(story));
    }
}
