using GymApp.Common.Application.Media;
using GymApp.Common.Domain;
using GymApp.Common.Presentation;
using GymApp.Modules.Progress.Application.Commands.ChangeProgressPhotoDate;
using GymApp.Modules.Progress.Application.Commands.UploadProgressPhotoFile;
using GymApp.Modules.Progress.Application.DTOs;
using GymApp.Modules.Progress.Application.SuccessStories;
using MediatR;

namespace GymApp.Modules.Progress.Presentation.Endpoints;

/// <summary>
/// Progress photos as real files (progress.photos, via FeatureRouteMap "progress/photos"): the app
/// uploads the image (multipart field "file") and reads it back from the authenticated file route.
/// The gym is the caller's token gym.
/// </summary>
internal sealed class ProgressPhotoFileEndpoints : IEndpoint
{
    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        app.MapPost("api/v1/progress/photos/upload", UploadAsync)
            .RequireAuthorization()
            .DisableAntiforgery()
            .WithTags("Progress")
            .WithSummary("Upload a progress photo file")
            .WithDescription("multipart/form-data: file (JPEG/PNG/WebP, max 8 MB), angle, date (yyyy-MM-dd), notes. Subject to the plan's photo limit.")
            .Produces<ApiResponse<ProgressPhotoDto>>(StatusCodes.Status201Created);

        app.MapPut("api/v1/progress/photos/{photoId:guid}/date", ChangeDateAsync)
            .RequireAuthorization()
            .WithTags("Progress")
            .WithSummary("Correct the day a progress photo was taken (its owner)")
            .Produces<ApiResponse<ProgressPhotoDto>>(StatusCodes.Status200OK);

        app.MapGet("api/v1/progress/photos/{photoId:guid}/file", (Guid photoId, HttpContext http, ISender sender, IMediaStorage media) =>
                SuccessStoryEndpoints.ServeAsync(http, media, c => sender.Send(new GetProgressPhotoFileQuery(c.UserId, c.GymId, photoId))))
            .RequireAuthorization()
            .WithTags("Progress")
            .WithSummary("A progress photo's image (the member, or their coach when shared)");
    }

    private static async Task<IResult> UploadAsync(HttpRequest request, ISender sender, CancellationToken cancellationToken)
    {
        if (!SuccessStoryEndpoints.TryCaller(request.HttpContext, out var caller))
            return ApiResults.Problem("GYM_CONTEXT_REQUIRED", "Sign in to a gym to upload photos.", StatusCodes.Status400BadRequest);
        if (!request.HasFormContentType)
            return ApiResults.Problem("Media.InvalidContentType", "Request must be multipart/form-data.", StatusCodes.Status400BadRequest);

        var form = await request.ReadFormAsync(cancellationToken);
        var file = form.Files["file"];
        if (file is null || file.Length == 0)
            return ApiResults.Problem(MediaRules.Empty);

        var date = DateOnly.TryParse(form["date"].ToString(), out var d) ? d : DateOnly.FromDateTime(DateTime.UtcNow);
        await using var content = file.OpenReadStream();
        var result = await sender.Send(new UploadProgressPhotoFileCommand(
            caller.UserId, caller.GymId, content, form["angle"].ToString(), date, NullIfEmpty(form["notes"].ToString())), cancellationToken);

        return result.IsSuccess ? ApiResults.Created(result.Value) : ApiResults.Problem(result.Error);
    }

    private static async Task<IResult> ChangeDateAsync(
        Guid photoId, ChangePhotoDateRequest body, HttpContext http, ISender sender, CancellationToken cancellationToken)
    {
        if (!CallerContext.TryGetUserId(http, out var userId))
            return ApiResults.Problem(new Error("Auth.UserMissing", "Authenticated user id is missing."));

        var result = await sender.Send(new ChangeProgressPhotoDateCommand(userId, photoId, body.Date), cancellationToken);
        return result.IsSuccess ? ApiResults.Ok(result.Value) : ApiResults.Problem(result.Error);
    }

    private static string? NullIfEmpty(string value) => string.IsNullOrWhiteSpace(value) ? null : value.Trim();
}

internal sealed record ChangePhotoDateRequest(DateOnly Date);
