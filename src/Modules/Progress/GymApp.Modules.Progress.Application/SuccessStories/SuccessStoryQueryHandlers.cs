using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Progress.Domain.Entities;
using GymApp.Modules.Progress.Domain.Enums;
using GymApp.Modules.Progress.Domain.Repositories;

namespace GymApp.Modules.Progress.Application.SuccessStories;

internal sealed class GetMySuccessStoriesQueryHandler : IQueryHandler<GetMySuccessStoriesQuery, IReadOnlyList<SuccessStoryDto>>
{
    private readonly ISuccessStoryRepository _stories;

    public GetMySuccessStoriesQueryHandler(ISuccessStoryRepository stories) => _stories = stories;

    public async Task<Result<IReadOnlyList<SuccessStoryDto>>> Handle(GetMySuccessStoriesQuery request, CancellationToken cancellationToken)
    {
        var mine = await _stories.GetByUserAsync(request.UserId, request.GymId, cancellationToken);
        return Result.Success<IReadOnlyList<SuccessStoryDto>>(mine.Select(s => SuccessStoryMapper.ToDto(s)).ToList());
    }
}

internal sealed class GetSuccessStoriesFeedQueryHandler : IQueryHandler<GetSuccessStoriesFeedQuery, IReadOnlyList<SuccessStoryDto>>
{
    private const int FeedSize = 10;
    private const int Window = 100;

    private readonly ISuccessStoryRepository _stories;
    private readonly IProgressGoalRepository _goals;
    private readonly ITrainerAssignmentLookup _assignments;
    private readonly IFeatureFlagService _flags;

    public GetSuccessStoriesFeedQueryHandler(
        ISuccessStoryRepository stories,
        IProgressGoalRepository goals,
        ITrainerAssignmentLookup assignments,
        IFeatureFlagService flags)
    {
        _stories = stories;
        _goals = goals;
        _assignments = assignments;
        _flags = flags;
    }

    public async Task<Result<IReadOnlyList<SuccessStoryDto>>> Handle(GetSuccessStoriesFeedQuery request, CancellationToken cancellationToken)
    {
        var gate = await SuccessStoryGate.CheckAsync(_flags, request.GymId, cancellationToken);
        if (gate != Error.None)
            return Result.Failure<IReadOnlyList<SuccessStoryDto>>(gate);

        var approved = await _stories.GetByStatusAsync(request.GymId, SuccessStoryStatus.Approved, Window, cancellationToken);
        var coaches = await _assignments.GetAssignedTrainersAsync(request.UserId, new[] { request.GymId }, cancellationToken);
        Guid? coach = coaches.TryGetValue(request.GymId, out var c) ? c : null;
        var goal = (await _goals.FindAsync(request.UserId, request.GymId, cancellationToken))?.Goal;

        var feed = approved
            .Where(s => s.UserId != request.UserId)
            .OrderByDescending(s => Relevance(s, coach, goal))
            .ThenByDescending(s => s.ModeratedAt)
            .Take(request.IsForDesk ? Window : FeedSize)
            .Select(s => SuccessStoryMapper.ToDto(s, coach))
            .ToList();
        return Result.Success<IReadOnlyList<SuccessStoryDto>>(feed);
    }

    /// <summary>Same coach and same goal: 3; same coach: 2; same goal: 1.</summary>
    private static int Relevance(SuccessStory story, Guid? coach, ProgressGoalType? goal) =>
        (coach is not null && story.TrainerId == coach ? 2 : 0) + (goal is not null && story.Goal == goal ? 1 : 0);
}

internal sealed class GetPendingSuccessStoriesQueryHandler : IQueryHandler<GetPendingSuccessStoriesQuery, IReadOnlyList<SuccessStoryDto>>
{
    private const int Max = 50;

    private readonly ISuccessStoryRepository _stories;
    private readonly IFeatureFlagService _flags;
    private readonly ITimeWithGymLookup _timeWithGym;

    public GetPendingSuccessStoriesQueryHandler(ISuccessStoryRepository stories, IFeatureFlagService flags, ITimeWithGymLookup timeWithGym)
    {
        _stories = stories;
        _flags = flags;
        _timeWithGym = timeWithGym;
    }

    public async Task<Result<IReadOnlyList<SuccessStoryDto>>> Handle(GetPendingSuccessStoriesQuery request, CancellationToken cancellationToken)
    {
        var gate = await SuccessStoryGate.CheckAsync(_flags, request.GymId, cancellationToken);
        if (gate != Error.None)
            return Result.Failure<IReadOnlyList<SuccessStoryDto>>(gate);

        var pending = await _stories.GetByStatusAsync(request.GymId, SuccessStoryStatus.Pending, Max, cancellationToken);
        var toReview = new List<SuccessStoryDto>();
        foreach (var story in pending)
        {
            var here = await _timeWithGym.GetAsync(request.GymId, story.UserId, cancellationToken);
            toReview.Add(SuccessStoryMapper.ToDto(story) with { WithGymSince = here.Since, SessionsTaken = here.Sessions });
        }

        return Result.Success<IReadOnlyList<SuccessStoryDto>>(toReview);
    }
}
