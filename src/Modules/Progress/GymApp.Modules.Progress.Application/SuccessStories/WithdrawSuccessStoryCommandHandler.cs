using GymApp.Common.Application.Abstractions;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Progress.Application.Abstractions;
using GymApp.Modules.Progress.Domain;
using GymApp.Modules.Progress.Domain.Repositories;

namespace GymApp.Modules.Progress.Application.SuccessStories;

/// <summary>Always allowed (even with the flag off): consent can be taken back at any time.</summary>
internal sealed class WithdrawSuccessStoryCommandHandler : ICommandHandler<WithdrawSuccessStoryCommand>
{
    private readonly ISuccessStoryRepository _stories;
    private readonly IDateTimeProvider _clock;
    private readonly IProgressUnitOfWork _unitOfWork;

    public WithdrawSuccessStoryCommandHandler(ISuccessStoryRepository stories, IDateTimeProvider clock, IProgressUnitOfWork unitOfWork)
    {
        _stories = stories;
        _clock = clock;
        _unitOfWork = unitOfWork;
    }

    public async Task<Result> Handle(WithdrawSuccessStoryCommand request, CancellationToken cancellationToken)
    {
        var story = await _stories.GetByIdAsync(request.StoryId, cancellationToken);
        if (story is null || !story.IsOwnedBy(request.UserId, request.GymId))
            return Result.Failure(ProgressErrors.StoryNotFound);

        story.Withdraw(_clock.UtcNow);
        await _unitOfWork.SaveChangesAsync(cancellationToken);
        return Result.Success();
    }
}
