using GymApp.Common.Presentation;
using GymApp.Modules.Identity.Application.Queries.LookupTraineeByPhone;
using GymApp.Modules.Identity.Domain.Errors;
using MediatR;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;

namespace GymApp.Api.Orchestration;

/// <summary>
/// Re-links an EXISTING trainee to the caller's gym ("Add existing member"). This is the
/// sanctioned path for adding a returning member whose phone/email already exists — it
/// reuses the account WITHOUT creating a duplicate or resetting their password, then runs
/// the same last step as staff-create (<see cref="DeskMembership"/>). The silent reuse that used
/// to live inside staff-create now lives here, behind an explicit staff confirmation.
/// </summary>
internal sealed class StaffLinkExistingMemberEndpoint : IEndpoint
{
    internal sealed record Request(string? Phone, string? Section, string? Email = null);

    /// <summary>The email they sign in with and their full name: the lookup before it hides a stranger's.</summary>
    internal sealed record Response(Guid UserId, string MemberNumber, string Email)
    {
        public required string FirstName { get; init; }
        public required string LastName { get; init; }
    }

    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        app.MapPost("api/v1/identity/users/staff-link-existing", HandleAsync)
        .WithTags("Identity")
        .WithSummary("Link an existing trainee to the staff's gym (returning member)")
        .WithDescription("Re-links an existing trainee (resolved by phone, or by email) to the caller's gym without creating a duplicate or resetting their password. Use after staff-lookup confirms identity. Returns 409 if the trainee is already active at another gym (One-Gym rule). Requires staff JWT with a gym claim.")
        .Produces<ApiResponse<Response>>(StatusCodes.Status201Created)
        .Produces<ApiResponse<object>>(StatusCodes.Status400BadRequest)
        .Produces<ApiResponse<object>>(StatusCodes.Status404NotFound)
        .Produces<ApiResponse<object>>(StatusCodes.Status409Conflict)
        .Produces<ApiResponse<object>>(StatusCodes.Status401Unauthorized)
        .RequireAuthorization("gym_staff");
    }

    private static async Task<IResult> HandleAsync(
        Request request,
        HttpContext http,
        ISender sender,
        DeskMembership desk)
    {
        var ct = http.RequestAborted;
        if (!StaffGymScope.TryGetGymId(http.User, out var gymId))
            return ApiResults.Problem(StaffGymScope.Missing);

        var lookup = await sender.Send(new LookupTraineeByPhoneQuery(request.Phone ?? "", request.Email), ct);
        if (lookup.IsFailure)
            return ApiResults.Problem(lookup.Error);

        // One-Gym pre-check: if the trainee is ACTIVE at a different gym, reject here —
        // before AddMember mutates this gym's MemberIds — so we never leave a half-linked
        // member (in MemberIds but with no Identity membership) when LinkMemberToGym would
        // fail the One-Gym rule anyway. (Active at THIS gym is fine — re-link is idempotent.)
        if (IsActiveElsewhere(lookup.Value.ActiveGymId, gymId))
            return ApiResults.Problem(UserErrors.AlreadyActiveInAnotherGym);

        var person = lookup.Value;
        var joined = await desk.JoinAsync(new(gymId, person.UserId, request.Section), ct);
        return joined.IsFailure
            ? ApiResults.Problem(joined.Error)
            : ApiResults.Created(new Response(person.UserId, joined.Value, person.Email) { FirstName = person.FirstName, LastName = person.LastName });
    }

    private static bool IsActiveElsewhere(Guid? activeGymId, Guid gymId) =>
        activeGymId is not null && activeGymId != gymId;
}
