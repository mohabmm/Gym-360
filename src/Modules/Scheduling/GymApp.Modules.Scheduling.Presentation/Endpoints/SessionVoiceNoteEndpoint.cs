using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Application.Media;
using GymApp.Common.Presentation;
using GymApp.Common.Presentation.FeatureFlags;
using GymApp.Modules.Scheduling.Application.VoiceNotes;
using MediatR;

namespace GymApp.Modules.Scheduling.Presentation.Endpoints;

/// <summary>
/// pt.voice_session_log (pilot): the coach records a short voice report on a session; the member
/// hears it and reads its text inside the session pages. Audio is served only to the session's
/// trainer and member. Hidden (403 FEATURE_DISABLED) when the gym's flag is off.
/// </summary>
internal sealed class SessionVoiceNoteEndpoint : IEndpoint
{
    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        Pilot(app.MapPost("api/v1/scheduling/sessions/{sessionId:guid}/voice-note", UploadAsync)
                .DisableAntiforgery(),
                "Record the session's voice report (trainer)")
            .WithDescription("multipart/form-data: file (M4A/AAC/MP3/OGG/WebM/WAV, max 10 MB), durationSeconds. Replaces an earlier recording. The text is produced right away when speech to text is set up on the server.")
            .Produces<ApiResponse<SessionVoiceNoteDto>>(StatusCodes.Status201Created)
            .Produces<ApiResponse<object>>(StatusCodes.Status403Forbidden)
            .Produces<ApiResponse<object>>(StatusCodes.Status404NotFound);

        Pilot(app.MapGet("api/v1/scheduling/sessions/{sessionId:guid}/voice-note", GetAsync),
                "The session's voice report (trainer or member)")
            .WithDescription("404 Scheduling.VoiceNoteNotFound when the coach has not recorded one.")
            .Produces<ApiResponse<SessionVoiceNoteDto>>(StatusCodes.Status200OK)
            .Produces<ApiResponse<object>>(StatusCodes.Status404NotFound);

        Pilot(app.MapGet("api/v1/scheduling/sessions/{sessionId:guid}/voice-note/audio", AudioAsync),
            "The voice report's audio (trainer or member)");

        Pilot(app.MapPut("api/v1/scheduling/sessions/{sessionId:guid}/voice-note/transcript", UpdateTranscriptAsync),
                "Fix or type the voice report's text (trainer)")
            .Produces<ApiResponse<SessionVoiceNoteDto>>(StatusCodes.Status200OK);

        Pilot(app.MapPost("api/v1/scheduling/sessions/{sessionId:guid}/voice-note/transcribe", RetryTranscriptAsync),
                "Turn the saved recording into text again (trainer)")
            .Produces<ApiResponse<SessionVoiceNoteDto>>(StatusCodes.Status200OK);
    }

    /// <summary>Every voice-report route: behind the pilot flag and signed in.</summary>
    private static RouteHandlerBuilder Pilot(RouteHandlerBuilder route, string summary) =>
        route
            .WithTags("Scheduling")
            .WithSummary(summary)
            .RequireFeature(FeatureKeys.PtVoiceSessionLog)
            .RequireAuthorization();

    private static IResult Reply<T>(GymApp.Common.Domain.Result<T> result) =>
        result.IsSuccess ? ApiResults.Ok(result.Value) : ApiResults.Problem(result.Error);

    private static async Task<IResult> GetAsync(Guid sessionId, HttpContext httpContext, ISender sender)
    {
        if (!CallerContext.TryGetUserId(httpContext, out var callerId))
            return Results.Unauthorized();
        return Reply(await sender.Send(new GetSessionVoiceNoteQuery(sessionId, callerId)));
    }

    private static async Task<IResult> AudioAsync(Guid sessionId, HttpContext httpContext, ISender sender, IAudioStorage audio)
    {
        if (!CallerContext.TryGetUserId(httpContext, out var callerId))
            return Results.Unauthorized();

        var found = await sender.Send(new GetSessionVoiceAudioQuery(sessionId, callerId));
        if (found.IsFailure)
            return ApiResults.Problem(found.Error);

        var file = await audio.OpenAsync(found.Value.StorageKey, httpContext.RequestAborted);
        if (file is null)
            return ApiResults.Problem("Scheduling.VoiceNoteNotFound", "The recording file was not found.", StatusCodes.Status404NotFound);

        httpContext.Response.Headers.CacheControl = "private, max-age=3600";
        return Results.File(file.Content, file.ContentType, enableRangeProcessing: true);
    }

    private static async Task<IResult> UpdateTranscriptAsync(
        Guid sessionId, UpdateSessionVoiceTranscriptRequest request, HttpContext httpContext, ISender sender)
    {
        if (!CallerContext.TryGetUserId(httpContext, out var trainerId))
            return Results.Unauthorized();
        return Reply(await sender.Send(new UpdateSessionVoiceTranscriptCommand(sessionId, trainerId, request.Transcript ?? string.Empty)));
    }

    private static async Task<IResult> RetryTranscriptAsync(Guid sessionId, HttpContext httpContext, ISender sender)
    {
        if (!CallerContext.TryGetUserId(httpContext, out var trainerId))
            return Results.Unauthorized();
        return Reply(await sender.Send(new RetrySessionVoiceTranscriptCommand(sessionId, trainerId)));
    }

    private static async Task<IResult> UploadAsync(Guid sessionId, HttpRequest request, ISender sender, CancellationToken cancellationToken)
    {
        if (!CallerContext.TryGetUserId(request.HttpContext, out var trainerId))
            return Results.Unauthorized();
        if (!request.HasFormContentType)
            return ApiResults.Problem("Audio.InvalidContentType", "Request must be multipart/form-data.", StatusCodes.Status400BadRequest);

        var form = await request.ReadFormAsync(cancellationToken);
        var file = form.Files["file"];
        if (file is null || file.Length == 0)
            return ApiResults.Problem(AudioRules.Empty);
        if (file.Length > AudioRules.MaxBytes)
            return ApiResults.Problem(AudioRules.TooLarge);

        var duration = int.TryParse(form["durationSeconds"].ToString(), out var seconds) ? Math.Clamp(seconds, 0, 600) : 0;
        await using var content = file.OpenReadStream();
        var result = await sender.Send(new RecordSessionVoiceNoteCommand(sessionId, trainerId, content, duration), cancellationToken);

        return result.IsSuccess ? ApiResults.Created(result.Value) : ApiResults.Problem(result.Error);
    }
}

internal sealed record UpdateSessionVoiceTranscriptRequest(string? Transcript);
