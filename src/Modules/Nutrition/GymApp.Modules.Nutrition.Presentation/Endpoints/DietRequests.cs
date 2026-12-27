using GymApp.Common.Presentation;
using MediatR;
using Microsoft.AspNetCore.Http;

namespace GymApp.Modules.Nutrition.Presentation.Endpoints;

/// <summary>What every diet endpoint does around its request.</summary>
internal static class DietRequests
{
    /// <summary>Resolves the caller from the token (gym, user), sends the request <paramref name="build"/> makes, maps the result.</summary>
    public static async Task<IResult> SendAsync<T>(HttpContext http, Func<Guid, Guid, IRequest<GymApp.Common.Domain.Result<T>>> build, ISender sender)
    {
        if (!CallerContext.TryGetUserId(http, out var userId))
            return Results.Unauthorized();
        if (!CallerContext.TryGetGymId(http, out var gymId))
            return ApiResults.Problem("GYM_CONTEXT_REQUIRED", "Select a gym first.", StatusCodes.Status400BadRequest);
        var result = await sender.Send(build(gymId, userId));
        return result.IsSuccess ? ApiResults.Ok(result.Value) : ApiResults.Problem(result.Error);
    }
}
