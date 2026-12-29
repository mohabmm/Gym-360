using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Application.Media;
using GymApp.Common.Domain;
using GymApp.Common.Presentation;
using GymApp.Common.Presentation.FeatureFlags;
using GymApp.Modules.Progress.Application.SuccessStories;
using MediatR;

namespace GymApp.Modules.Progress.Presentation.Endpoints;

/// <summary>
/// pt.success_stories. The gym always comes from the caller's token (never a header), so a story
/// is only ever read inside its own gym. Withdrawing works even with the flag off (consent can be
/// taken back at any time).
/// </summary>
internal sealed class SuccessStoryEndpoints : IEndpoint
{
    internal sealed record SubmitStoryRequest(Guid BeforePhotoId, Guid AfterPhotoId, bool Anonymous, string ConsentText);

    /// <param name="Reason">Optional: a line the member reads.</param>
    internal sealed record StoryAnswerRequest(string? Reason);

    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        var member = app.MapGroup("api/v1/progress/stories").WithTags("Progress").RequireAuthorization();

        member.MapPost("", (SubmitStoryRequest r, HttpContext http, ISender sender) =>
                Run(http, c => sender.Send(new SubmitSuccessStoryCommand(c.UserId, c.GymId, r.BeforePhotoId, r.AfterPhotoId, r.Anonymous, r.ConsentText))))
            .RequireAuthorization("trainee")
            .RequireFeature(FeatureKeys.PtSuccessStories)
            .WithSummary("Share my before/after with other members (waits for staff review)")
            .Produces<ApiResponse<SuccessStoryDto>>(StatusCodes.Status200OK);

        member.MapGet("mine", (HttpContext http, ISender sender) =>
                Run(http, c => sender.Send(new GetMySuccessStoriesQuery(c.UserId, c.GymId))))
            .RequireFeature(FeatureKeys.PtSuccessStories)
            .WithSummary("My shared stories and their review status");

        member.MapDelete("{storyId:guid}", (Guid storyId, HttpContext http, ISender sender) =>
                RunPlain(http, c => sender.Send(new WithdrawSuccessStoryCommand(c.UserId, c.GymId, storyId))))
            .AlwaysOn()
            .WithSummary("Withdraw my story (hidden at once)");

        member.MapGet("", (HttpContext http, ISender sender) =>
                Run(http, c => sender.Send(new GetSuccessStoriesFeedQuery(c.UserId, c.GymId) { IsForDesk = c.IsStaff })))
            .RequireFeature(FeatureKeys.PtSuccessStories)
            .WithSummary("Approved stories at my gym: same coach first, then same goal");

        member.MapGet("{storyId:guid}/{side:regex(^(before|after)$)}", (Guid storyId, string side, HttpContext http, ISender sender, IMediaStorage media) =>
                ServeAsync(http, media, c => sender.Send(new GetSuccessStoryPhotoQuery(c.UserId, c.GymId, storyId, side == "after", c.IsStaff))))
            .RequireFeature(FeatureKeys.PtSuccessStories)
            .WithSummary("A story photo (side = before | after)");

        member.MapGet("pending", (HttpContext http, ISender sender) =>
                Run(http, c => sender.Send(new GetPendingSuccessStoriesQuery(c.GymId))))
            .RequireAuthorization("gym_staff")
            .RequireFeature(FeatureKeys.PtSuccessStories)
            .WithSummary("Stories waiting for review (staff)");

        member.MapPost("{storyId:guid}/approve", (Guid storyId, HttpContext http, ISender sender) =>
                Run(http, c => sender.Send(new ModerateSuccessStoryCommand(c.UserId, c.GymId, storyId, true))))
            .RequireAuthorization("gym_staff")
            .RequireFeature(FeatureKeys.PtSuccessStories)
            .WithSummary("Approve a story (staff)");

        member.MapPost("{storyId:guid}/reject", (Guid storyId, StoryAnswerRequest? answer, HttpContext http, ISender sender) =>
                Run(http, c => sender.Send(new ModerateSuccessStoryCommand(c.UserId, c.GymId, storyId, false) { Reason = answer?.Reason })))
            .RequireAuthorization("gym_staff")
            .RequireFeature(FeatureKeys.PtSuccessStories)
            .WithSummary("Reject a story (staff), with a line to the member if wanted");

        member.MapPost("{storyId:guid}/take-down", (Guid storyId, StoryAnswerRequest? answer, HttpContext http, ISender sender) =>
                Run(http, c => sender.Send(new TakeDownSuccessStoryCommand(c.UserId, c.GymId, storyId, answer?.Reason))))
            .RequireAuthorization("gym_owner_or_manager")
            .AlwaysOn()
            .WithSummary("Take down a story members see (owner or manager)");
    }

    internal static async Task<IResult> ServeAsync(HttpContext http, IMediaStorage media, Func<CallerInfo, Task<Result<MediaRef>>> find)
    {
        if (!TryCaller(http, out var caller))
            return GymRequired();

        var found = await find(caller);
        if (found.IsFailure)
            return ApiResults.Problem(found.Error);

        var file = await media.OpenAsync(found.Value.StorageKey, http.RequestAborted);
        if (file is null)
            return ApiResults.Problem("Progress.PhotoNotFound", "The photo file was not found.", StatusCodes.Status404NotFound);

        http.Response.Headers.CacheControl = "private, max-age=86400";
        return Results.File(file.Content, file.ContentType);
    }

    private static async Task<IResult> Run<T>(HttpContext http, Func<CallerInfo, Task<Result<T>>> send)
    {
        if (!TryCaller(http, out var caller))
            return GymRequired();
        var result = await send(caller);
        return result.IsSuccess ? ApiResults.Ok(result.Value) : ApiResults.Problem(result.Error);
    }

    private static async Task<IResult> RunPlain(HttpContext http, Func<CallerInfo, Task<Result>> send)
    {
        if (!TryCaller(http, out var caller))
            return GymRequired();
        var result = await send(caller);
        return result.IsSuccess ? ApiResults.Ok(new { withdrawn = true }) : ApiResults.Problem(result.Error);
    }

    internal static bool TryCaller(HttpContext http, out CallerInfo caller)
    {
        caller = default;
        if (!CallerContext.TryGetUserId(http, out var userId) || !CallerContext.TryGetGymId(http, out var gymId))
            return false;
        caller = new CallerInfo(userId, gymId, http.User.HasClaim(c => c.Type == "staffRole"));
        return true;
    }

    private static IResult GymRequired() =>
        ApiResults.Problem("GYM_CONTEXT_REQUIRED", "Sign in to a gym to use success stories.", StatusCodes.Status400BadRequest);
}

/// <summary>The signed-in user and the gym in their token.</summary>
internal readonly record struct CallerInfo(Guid UserId, Guid GymId, bool IsStaff);
