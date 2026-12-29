using GymApp.Common.Application.Abstractions;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Progress.Application.Abstractions;
using GymApp.Modules.Progress.Domain;
using GymApp.Modules.Progress.Domain.Entities;
using GymApp.Modules.Progress.Domain.Repositories;
using GymApp.Modules.Progress.IntegrationEvents;

namespace GymApp.Modules.Progress.Application.SuccessStories;

internal sealed class ModerateSuccessStoryCommandHandler : ICommandHandler<ModerateSuccessStoryCommand, SuccessStoryDto>
{
    private readonly ISuccessStoryRepository _stories;
    private readonly IFeatureFlagService _flags;
    private readonly IDateTimeProvider _clock;
    private readonly IIntegrationEventPublisher _events;
    private readonly IProgressUnitOfWork _unitOfWork;

    public ModerateSuccessStoryCommandHandler(
        ISuccessStoryRepository stories,
        IFeatureFlagService flags,
        IDateTimeProvider clock,
        IIntegrationEventPublisher events,
        IProgressUnitOfWork unitOfWork)
    {
        _stories = stories;
        _flags = flags;
        _clock = clock;
        _events = events;
        _unitOfWork = unitOfWork;
    }

    public async Task<Result<SuccessStoryDto>> Handle(ModerateSuccessStoryCommand request, CancellationToken cancellationToken)
    {
        var gate = await SuccessStoryGate.CheckAsync(_flags, request.GymId, cancellationToken);
        if (gate != Error.None)
            return Result.Failure<SuccessStoryDto>(gate);

        var story = await _stories.GetByIdAsync(request.StoryId, cancellationToken);
        if (story is null || story.GymId != request.GymId)
            return Result.Failure<SuccessStoryDto>(ProgressErrors.StoryNotFound);

        var moderated = request.Approve
            ? story.Approve(request.StaffId, _clock.UtcNow)
            : story.Reject(request.StaffId, _clock.UtcNow);
        if (moderated.IsFailure)
            return Result.Failure<SuccessStoryDto>(moderated.Error);

        _events.Enqueue(Outcome(story, request));
        await _unitOfWork.SaveChangesAsync(cancellationToken);
        return Result.Success(SuccessStoryMapper.ToDto(story));
    }

    private static IIntegrationEvent Outcome(SuccessStory story, ModerateSuccessStoryCommand answer) => answer.Approve
        ? new SuccessStoryApprovedIntegrationEvent(story.Id, story.GymId, story.UserId)
        : new SuccessStoryRejectedIntegrationEvent(story.Id, story.GymId, story.UserId, answer.Reason);
}
