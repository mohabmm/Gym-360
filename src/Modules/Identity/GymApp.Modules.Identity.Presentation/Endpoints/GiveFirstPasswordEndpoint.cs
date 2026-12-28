using System.Security.Claims;
using GymApp.Common.Domain;
using GymApp.Common.Presentation;
using GymApp.Modules.Identity.Application.Commands.GiveFirstPassword;
using MediatR;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;

namespace GymApp.Modules.Identity.Presentation.Endpoints;

/// <summary>
/// For anybody working at the gym. Whom they may give one to goes by their job there: see
/// <see cref="PasswordGiverRank"/>.
/// </summary>
internal sealed class GiveFirstPasswordEndpoint : IEndpoint
{
    private static readonly Error GymMissing = new(
        "Auth.GymContextMissing", "Staff JWT is missing a gym scope. Re-login or call /identity/select-gym.");

    /// <param name="Email">Only for someone brought in from an old list with no email.</param>
    internal sealed record Request(string? Email);

    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        app.MapPost("api/v1/identity/users/{userId:guid}/first-password", HandleAsync)
            .WithTags("Identity")
            .WithSummary("Give somebody of the gym a new password (staff-driven)")
            .WithDescription("For a password that was lost, or a member brought in from an old list. Always makes a new random password, whatever the first-password switch says, returned once as `initialPassword`; the old one and every signed-in phone stop working, and the person is asked to choose their own at the next sign-in. Reception may do it for members and coaches (they find a notice about it in their app), a manager also for receptionists, the owner for all the staff. Returns 400 `User.SignInEmailMissing` when the account has no real email yet: send it again with `email`. Returns 404 for anyone else, the caller included.")
            .Produces<ApiResponse<GivenPasswordResponse>>(StatusCodes.Status200OK)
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

        var giver = new PasswordGiver(staffId, RankOf(http.User), gymId);
        return GivenPasswordResponse.Answer(userId, await sender.Send(new GiveFirstPasswordCommand(userId, giver, request.Email), http.RequestAborted));
    }

    private static PasswordGiverRank RankOf(ClaimsPrincipal staff)
    {
        if (staff.HasClaim("staffRole", "owner"))
            return PasswordGiverRank.Owner;

        // "Owner", "Manager" or "Receptionist", from the gym's staff list.
        return Enum.TryParse<PasswordGiverRank>(staff.FindFirstValue("staffSubRole"), ignoreCase: true, out var job) && job != PasswordGiverRank.SuperAdmin
            ? job
            : PasswordGiverRank.Reception;
    }
}

/// <param name="InitialPassword">Said once, for whoever asked to pass on.</param>
internal sealed record GivenPasswordResponse(Guid UserId, string Email, string InitialPassword)
{
    /// <summary>Never the password itself: this text can reach a log.</summary>
    public override string ToString() => nameof(GivenPasswordResponse);

    public static IResult Answer(Guid userId, Result<GivenFirstPassword> given) =>
        given.IsSuccess
            ? ApiResults.Ok(new GivenPasswordResponse(userId, given.Value.Email, given.Value.InitialPassword))
            : ApiResults.Problem(given.Error);
}
