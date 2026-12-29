using GymApp.Common.Application.Messaging;

namespace GymApp.Modules.Progress.Application.SuccessStories;

/// <summary>The member shares a before/after from two of their own uploaded progress photos.</summary>
public sealed record SubmitSuccessStoryCommand(
    Guid UserId,
    Guid GymId,
    Guid BeforePhotoId,
    Guid AfterPhotoId,
    bool Anonymous,
    string ConsentText) : ICommand<SuccessStoryDto>;

/// <summary>The member takes their story back; it is hidden at once.</summary>
public sealed record WithdrawSuccessStoryCommand(Guid UserId, Guid GymId, Guid StoryId) : ICommand;

/// <summary>Staff approve (true) or reject (false) a pending story at their gym.</summary>
public sealed record ModerateSuccessStoryCommand(Guid StaffId, Guid GymId, Guid StoryId, bool Approve) : ICommand<SuccessStoryDto>
{
    /// <summary>Why it is not shown, in the gym's words, for the member to read. Optional.</summary>
    public string? Reason { get; init; }
}

/// <summary>The gym takes down a story members see. Sending it again is fine.</summary>
public sealed record TakeDownSuccessStoryCommand(Guid StaffId, Guid GymId, Guid StoryId, string? Reason) : ICommand<SuccessStoryDto>;

/// <summary>The member's own stories, newest first.</summary>
public sealed record GetMySuccessStoriesQuery(Guid UserId, Guid GymId) : IQuery<IReadOnlyList<SuccessStoryDto>>;

/// <summary>Approved stories at the gym for a member to see: same coach first, then same goal.</summary>
public sealed record GetSuccessStoriesFeedQuery(Guid UserId, Guid GymId) : IQuery<IReadOnlyList<SuccessStoryDto>>
{
    /// <summary>The desk looks after them, so it gets every one, the newest first.</summary>
    public bool IsForDesk { get; init; }
}

/// <summary>Stories waiting for staff review at the gym.</summary>
public sealed record GetPendingSuccessStoriesQuery(Guid GymId) : IQuery<IReadOnlyList<SuccessStoryDto>>;

/// <summary>One of a story's photos: approved stories to anyone at the gym; otherwise the owner or staff.</summary>
public sealed record GetSuccessStoryPhotoQuery(Guid CallerId, Guid GymId, Guid StoryId, bool After, bool IsStaff) : IQuery<MediaRef>;

/// <summary>A progress photo's file: the member, or their coach when the photo is shared with them.</summary>
public sealed record GetProgressPhotoFileQuery(Guid CallerId, Guid GymId, Guid PhotoId) : IQuery<MediaRef>;
