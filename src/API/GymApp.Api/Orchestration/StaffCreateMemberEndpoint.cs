using GymApp.Common.Presentation;
using GymApp.Modules.Gyms.Application.Queries.CanJoinGym;
using GymApp.Modules.Identity.Application.Commands.CreateMemberByStaff;
using MediatR;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;

namespace GymApp.Api.Orchestration;

internal sealed class StaffCreateMemberEndpoint : IEndpoint
{
    internal sealed record Request(
        string FirstName,
        string LastName,
        string Phone,
        string? Email,
        string? Section,
        string? NationalId);

    internal sealed record Response(Guid UserId, string InitialPassword, string MemberNumber)
    {
        /// <summary>Never the password itself: this text can reach a log.</summary>
        public override string ToString() => nameof(Response);
    }

    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        app.MapPost("api/v1/identity/users/staff-create", HandleAsync)
        .WithTags("Identity")
        .WithSummary("Create a member user account (staff-driven) and link to gym")
        .WithDescription("Creates a NEW User with role=Trainee on behalf of a gym staff member, registers a unique MemberNumber for the gym, and links the user to the staff's gym. Their first password comes back once, as `initialPassword`: the one everybody starts with, or a random one of their own when the super admin switched that on (Settings, Security). They are asked to choose a new one at the first sign-in. Returns 409 if the phone/email already belongs to a member — use `staff-lookup` + `staff-link-existing` to re-link a returning member instead. Requires staff JWT with a gym claim.")
        .Produces<ApiResponse<Response>>(StatusCodes.Status201Created)
        .Produces<ApiResponse<object>>(StatusCodes.Status400BadRequest)
        .Produces<ApiResponse<object>>(StatusCodes.Status401Unauthorized)
        .RequireAuthorization("gym_staff");
    }

    private static async Task<IResult> HandleAsync(Request request, HttpContext http, ISender sender, DeskMembership desk)
    {
        var ct = http.RequestAborted;
        if (!StaffGymScope.TryGetGymId(http.User, out var gymId))
            return ApiResults.Problem(StaffGymScope.Missing);

        // Before the account: one made first keeps the phone and email of a member the gym has no room for.
        var room = await sender.Send(new CanAddMemberQuery(gymId), ct);
        if (room.IsFailure)
            return ApiResults.Problem(room.Error);

        var created = await sender.Send(
            new CreateMemberByStaffCommand(request.FirstName, request.LastName, request.Phone, request.Email, request.NationalId), ct);
        if (created.IsFailure)
            return ApiResults.Problem(created.Error);

        // The number goes back to the app: it is shown on the member's profile and QR screen.
        var joined = await desk.JoinAsync(new(gymId, created.Value.UserId, request.Section), ct);
        return joined.IsFailure
            ? ApiResults.Problem(joined.Error)
            : ApiResults.Created(new Response(created.Value.UserId, created.Value.InitialPassword, joined.Value));
    }
}
