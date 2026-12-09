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

internal sealed class SubmitSuccessStoryCommandHandler : ICommandHandler<SubmitSuccessStoryCommand, SuccessStoryDto>
{
    private readonly ISuccessStoryRepository _stories;
    private readonly StorySubmissionBuilder _builder;
    private readonly IFeatureFlagService _flags;
    private readonly IIntegrationEventPublisher _events;
    private readonly IProgressUnitOfWork _unitOfWork;

    public SubmitSuccessStoryCommandHandler(
        ISuccessStoryRepository stories,
        StorySubmissionBuilder builder,
        IFeatureFlagService flags,
        IIntegrationEventPublisher events,
        IProgressUnitOfWork unitOfWork)
    {
        _stories = stories;
        _builder = builder;
        _flags = flags;
        _events = events;
        _unitOfWork = unitOfWork;
    }

    public async Task<Result<SuccessStoryDto>> Handle(SubmitSuccessStoryCommand request, CancellationToken cancellationToken)
    {
        var denied = await CheckAsync(request, cancellationToken);
        if (denied != Error.None)
            return Result.Failure<SuccessStoryDto>(denied);

        var submission = await _builder.BuildAsync(request, cancellationToken);
        if (submission.IsFailure)
            return Result.Failure<SuccessStoryDto>(submission.Error);

        var story = SuccessStory.Submit(submission.Value);
        if (story.IsFailure)
            return Result.Failure<SuccessStoryDto>(story.Error);

        await _stories.AddAsync(story.Value, cancellationToken);
        _events.Enqueue(new SuccessStorySubmittedIntegrationEvent(story.Value.Id, request.GymId, request.UserId));
        await _unitOfWork.SaveChangesAsync(cancellationToken);
        return Result.Success(SuccessStoryMapper.ToDto(story.Value));
    }

    private async Task<Error> CheckAsync(SubmitSuccessStoryCommand request, CancellationToken cancellationToken)
    {
        var gate = await SuccessStoryGate.CheckAsync(_flags, request.GymId, cancellationToken);
        if (gate != Error.None)
            return gate;

        var mine = await _stories.GetByUserAsync(request.UserId, request.GymId, cancellationToken);
        return mine.Any(s => s.IsLive) ? ProgressErrors.StoryAlreadyShared : Error.None;
    }
}
