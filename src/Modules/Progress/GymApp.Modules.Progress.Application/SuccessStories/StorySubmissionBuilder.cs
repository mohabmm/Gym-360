using GymApp.Common.Application.Abstractions;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Identity.Shared;
using GymApp.Modules.Progress.Application.Abstractions;
using GymApp.Modules.Progress.Domain;
using GymApp.Modules.Progress.Domain.Entities;
using GymApp.Modules.Progress.Domain.Repositories;
using GymApp.Modules.Progress.Domain.ValueObjects;

namespace GymApp.Modules.Progress.Application.SuccessStories;

/// <summary>The member's photos plus the facts the story shows, ready for <see cref="SuccessStory.Submit"/>.</summary>
internal sealed class StorySubmissionBuilder
{
    private readonly IProgressPhotoRepository _photos;
    private readonly StoryFactsReader _facts;
    private readonly ITimeWithGymLookup _timeWithGym;
    private readonly IDateTimeProvider _clock;

    public StorySubmissionBuilder(
        IProgressPhotoRepository photos, StoryFactsReader facts, ITimeWithGymLookup timeWithGym, IDateTimeProvider clock)
    {
        _photos = photos;
        _facts = facts;
        _timeWithGym = timeWithGym;
        _clock = clock;
    }

    public async Task<Result<SuccessStorySubmission>> BuildAsync(SubmitSuccessStoryCommand request, CancellationToken cancellationToken)
    {
        var before = await PhotoAsync(request.BeforePhotoId, cancellationToken);
        var after = await PhotoAsync(request.AfterPhotoId, cancellationToken);
        if (before is null || after is null)
            return Result.Failure<SuccessStorySubmission>(ProgressErrors.StoryPhotoNotFound);

        var span = new StorySpan(before, after, request.GymId);
        return Result.Success(new SuccessStorySubmission
        {
            UserId = request.UserId,
            GymId = request.GymId,
            TrainerId = await _facts.CoachAsync(request.UserId, request.GymId, cancellationToken),
            Goal = await _facts.GoalAsync(request.UserId, request.GymId, cancellationToken),
            Before = before,
            After = after,
            WithGymSince = (await _timeWithGym.GetAsync(request.GymId, request.UserId, cancellationToken)).Since,
            WeightChangeKg = await _facts.WeightChangeAsync(span, cancellationToken),
            DisplayName = request.Anonymous ? null : await _facts.ShortNameAsync(request.UserId, cancellationToken),
            ConsentText = request.ConsentText,
            NowUtc = _clock.UtcNow,
        });
    }

    private async Task<StoryPhoto?> PhotoAsync(Guid id, CancellationToken cancellationToken)
    {
        var photo = await _photos.GetByIdAsync(id, cancellationToken);
        return photo is null ? null : new StoryPhoto(photo.Id, photo.UserId, photo.Date, photo.StorageKey is not null);
    }
}

/// <summary>The before and after photos of one story, at one gym.</summary>
internal sealed record StorySpan(StoryPhoto Before, StoryPhoto After, Guid GymId);

/// <summary>Facts about the member read at submit time, so the story never shows what they did not log.</summary>
internal sealed class StoryFactsReader
{
    private readonly IBodyMetricEntryRepository _metrics;
    private readonly IProgressGoalRepository _goals;
    private readonly ITrainerAssignmentLookup _assignments;
    private readonly IUserDisplayLookup _users;

    public StoryFactsReader(
        IBodyMetricEntryRepository metrics,
        IProgressGoalRepository goals,
        ITrainerAssignmentLookup assignments,
        IUserDisplayLookup users)
    {
        _metrics = metrics;
        _goals = goals;
        _assignments = assignments;
        _users = users;
    }

    public async Task<Guid?> CoachAsync(Guid userId, Guid gymId, CancellationToken cancellationToken)
    {
        var coaches = await _assignments.GetAssignedTrainersAsync(userId, new[] { gymId }, cancellationToken);
        return coaches.TryGetValue(gymId, out var coach) ? coach : null;
    }

    public async Task<Domain.Enums.ProgressGoalType?> GoalAsync(Guid userId, Guid gymId, CancellationToken cancellationToken) =>
        (await _goals.FindAsync(userId, gymId, cancellationToken))?.Goal;

    public async Task<string?> ShortNameAsync(Guid userId, CancellationToken cancellationToken)
    {
        var names = await _users.GetDisplayNamesAsync(new[] { userId }, cancellationToken);
        return names.TryGetValue(userId, out var user) ? StoryFacts.ShortName(user.FullName) : null;
    }

    /// <summary>
    /// Weight (kg) logged nearest each photo date (see <see cref="StoryFacts.ReachBetween"/>); null when
    /// either is missing, or when the after photo is not dated after the before one.
    /// </summary>
    public async Task<decimal?> WeightChangeAsync(StorySpan span, CancellationToken cancellationToken)
    {
        if (span.After.Date <= span.Before.Date)
            return null;

        var reach = StoryFacts.ReachBetween(span.Before.Date, span.After.Date);
        var range = new DateRange(span.Before.Date.AddDays(-reach), span.After.Date.AddDays(reach));
        var weighed = (await _metrics.GetByUserAsync(span.Before.UserId, span.GymId, range, cancellationToken))
            .Where(e => e.Weight is not null)
            .ToList();
        return StoryFacts.Change(StoryFacts.Nearest(weighed, span.Before.Date, reach), StoryFacts.Nearest(weighed, span.After.Date, reach));
    }
}
