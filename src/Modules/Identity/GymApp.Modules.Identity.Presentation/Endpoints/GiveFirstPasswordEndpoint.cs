using System.Security.Claims;
using GymApp.Common.Domain;
using GymApp.Common.Presentation;
using GymApp.Modules.Identity.Application.Commands.GiveFirstPassword;
using MediatR;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;

namespace GymApp.Modules.Identity.Presentation.Endpoints;

/// <summary>Same people as those who may add a member or a coach: any staff of the gym.</summary>
internal sealed class GiveFirstPasswordEndpoint : IEndpoint
{
    private static readonly Error GymMissing = new(
        "Auth.GymContextMissing", "Staff JWT is missing a gym scope. Re-login or call /identity/select-gym.");

    /// <param name="Email">Only for someone brought in from an old list with no email.</param>
    internal sealed record Request(string? Email);

    internal sealed record Response(Guid UserId, string Email, string InitialPassword);

    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        app.MapPost("api/v1/identity/users/{userId:guid}/first-password", HandleAsync)
            .WithTags("Identity")
            .WithSummary("Give a member or coach of the gym a new first password (staff-driven)")
            .WithDescription("For a first password that was lost, or a member brought in from an old list. Makes a new random password, returned once as `initialPassword`; the old one and every signed-in phone stop working. Returns 400 `User.SignInEmailMissing` when the account has no real email yet: send it again with `email`. Returns 404 for anyone who is not a member or coach of the caller's gym.")
            .Produces<ApiResponse<Response>>(StatusCodes.Status200OK)
            .Produces<ApiResponse<object>>(StatusCodes.Status400BadRequest)
            .Produces<ApiResponse<object>>(StatusCodes.Status401Unauthorized)
            .Produces<ApiResponse<object>>(StatusCodes.Status403Forbidden)
            .Produces<ApiResponse<object>>(StatusCodes.Status404NotFound)
            .RequireAuthorization("gym_staff");
    }

    private static async Task<IResult> HandleAsync(Guid userId, Request request, HttpContext http, ISender sender)
    {
        if (!Guid.TryParse(http.User.FindFirstValue("gymId"), out var gymId) || !UserContext.TryGetUserId(http, out var staffId))
            return ApiResults.Problem(GymMissing);

        var given = await sender.Send(new GiveFirstPasswordCommand(gymId, userId, staffId, request.Email), http.RequestAborted);

        return given.IsSuccess
            ? ApiResults.Ok(new Response(userId, given.Value.Email, given.Value.InitialPassword))
            : ApiResults.Problem(given.Error);
    }
}
