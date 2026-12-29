using GymApp.Common.Application.Media;
using GymApp.Common.Presentation;
using GymApp.Modules.Identity.Application.Commands.SetProfilePhoto;
using GymApp.Modules.Identity.Application.Services;
using MediatR;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;

namespace GymApp.Modules.Identity.Presentation.Endpoints;

/// <summary>The signed-in person's own picture (a coach's shows on the page their clients open), and the picture itself.</summary>
internal sealed class ProfilePhotoEndpoints : IEndpoint
{
    internal sealed record Response(string PhotoUrl);

    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        app.MapPost("api/v1/identity/profile/photo", UploadAsync)
            .RequireAuthorization()
            .DisableAntiforgery()
            .WithTags("Identity")
            .WithSummary("Set the authenticated user's own picture")
            .WithDescription("multipart/form-data: file (JPEG/PNG/WebP, max 8 MB). The one before is deleted.")
            .Produces<ApiResponse<Response>>(StatusCodes.Status200OK);

        app.MapGet("api/v1/identity/photos/{gym}/{file}", ServeAsync)
            .AllowAnonymous()
            .WithTags("Identity")
            .WithSummary("A profile picture, at the address the profile gives");
    }

    private static async Task<IResult> UploadAsync(HttpRequest request, ISender sender, CancellationToken cancellationToken)
    {
        if (!CallerContext.TryGetUserId(request.HttpContext, out var userId) || !CallerContext.TryGetGymId(request.HttpContext, out var gymId))
            return ApiResults.Problem("GYM_CONTEXT_REQUIRED", "Sign in to a gym to set your picture.", StatusCodes.Status400BadRequest);
        if (!request.HasFormContentType)
            return ApiResults.Problem("Media.InvalidContentType", "Request must be multipart/form-data.", StatusCodes.Status400BadRequest);

        var form = await request.ReadFormAsync(cancellationToken);
        var file = form.Files["file"];
        if (file is null || file.Length == 0)
            return ApiResults.Problem(MediaRules.Empty);

        await using var content = file.OpenReadStream();
        var result = await sender.Send(new SetProfilePhotoCommand(userId, gymId, content), cancellationToken);
        return result.IsSuccess ? ApiResults.Ok(new Response(result.Value)) : ApiResults.Problem(result.Error);
    }

    private static async Task<IResult> ServeAsync(string gym, string file, HttpContext http, IMediaStorage media)
    {
        var photo = await media.OpenAsync(ProfilePhotos.KeyOf(gym, file), http.RequestAborted);
        if (photo is null)
            return Results.NotFound();

        // A new picture gets a new address, so this one never changes.
        http.Response.Headers.CacheControl = "public, max-age=2592000";
        return Results.File(photo.Content, photo.ContentType);
    }
}
