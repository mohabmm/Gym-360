using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Progress.Application.Services;
using GymApp.Modules.Progress.Domain;
using GymApp.Modules.Progress.Domain.Entities;
using GymApp.Modules.Progress.Domain.Enums;
using GymApp.Modules.Progress.Domain.Repositories;

namespace GymApp.Modules.Progress.Application.SuccessStories;

/// <summary>
/// A story photo: an approved story to anyone at its gym; a pending/rejected one to its owner or staff;
/// a withdrawn one to nobody but its owner. Unknown → not found (never "forbidden", to not leak ids).
/// </summary>
internal sealed class GetSuccessStoryPhotoQueryHandler : IQueryHandler<GetSuccessStoryPhotoQuery, MediaRef>
{
    private readonly ISuccessStoryRepository _stories;
    private readonly IProgressPhotoRepository _photos;

    public GetSuccessStoryPhotoQueryHandler(ISuccessStoryRepository stories, IProgressPhotoRepository photos)
    {
        _stories = stories;
        _photos = photos;
    }

    public async Task<Result<MediaRef>> Handle(GetSuccessStoryPhotoQuery request, CancellationToken cancellationToken)
    {
        var story = await _stories.GetByIdAsync(request.StoryId, cancellationToken);
        if (story is null || !MayView(story, request))
            return Result.Failure<MediaRef>(ProgressErrors.StoryNotFound);

        var photo = await _photos.GetByIdAsync(request.After ? story.AfterPhotoId : story.BeforePhotoId, cancellationToken);
        return photo?.StorageKey is { } key
            ? Result.Success(new MediaRef(key))
            : Result.Failure<MediaRef>(ProgressErrors.PhotoNotFound);
    }

    private static bool MayView(SuccessStory story, GetSuccessStoryPhotoQuery request)
    {
        if (story.GymId != request.GymId)
            return false;
        if (story.UserId == request.CallerId || story.Status == SuccessStoryStatus.Approved)
            return true;
        return request.IsStaff && story.Status != SuccessStoryStatus.Withdrawn;
    }
}

/// <summary>A progress photo's file: its owner, or a coach with the member as a client when it is shared.</summary>
internal sealed class GetProgressPhotoFileQueryHandler : IQueryHandler<GetProgressPhotoFileQuery, MediaRef>
{
    private readonly IProgressPhotoRepository _photos;
    private readonly ITrainerAssignmentLookup _assignments;

    public GetProgressPhotoFileQueryHandler(IProgressPhotoRepository photos, ITrainerAssignmentLookup assignments)
    {
        _photos = photos;
        _assignments = assignments;
    }

    public async Task<Result<MediaRef>> Handle(GetProgressPhotoFileQuery request, CancellationToken cancellationToken)
    {
        var photo = await _photos.GetByIdAsync(request.PhotoId, cancellationToken);
        if (photo?.StorageKey is not { } key || !await MayViewAsync(photo, request, cancellationToken))
            return Result.Failure<MediaRef>(ProgressErrors.PhotoNotFound);

        return Result.Success(new MediaRef(key));
    }

    private async Task<bool> MayViewAsync(ProgressPhoto photo, GetProgressPhotoFileQuery request, CancellationToken cancellationToken)
    {
        if (photo.GymId != request.GymId)
            return false;
        if (photo.UserId == request.CallerId)
            return true;
        if (!photo.IsSharedWithTrainer)
            return false;

        var subject = new ProgressSubject(photo.UserId, photo.GymId, request.CallerId);
        return await ProgressAccess.CheckCoachAsync(_assignments, subject, cancellationToken) == Error.None;
    }
}
