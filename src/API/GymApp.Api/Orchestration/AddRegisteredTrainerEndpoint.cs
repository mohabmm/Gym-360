using GymApp.Common.Presentation;
using GymApp.Modules.Gyms.Application.Commands.AddTrainer;
using GymApp.Modules.Identity.Application.Commands.LinkRegisteredTrainer;
using MediatR;

namespace GymApp.Api.Orchestration;

/// <summary>
/// Adds a coach who made their own account and waits for a gym, in one step. The desk used to be shown
/// a page of requests that could never have one in it.
/// </summary>
internal sealed class AddRegisteredTrainerEndpoint : IEndpoint
{
    /// <param name="Contact">The phone or the email the coach signed up with.</param>
    internal sealed record Request(string? Contact);

    internal sealed record Response(Guid UserId, string FirstName, string LastName);

    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        app.MapPost("api/v1/identity/users/staff-add-registered-trainer", HandleAsync)
        .WithTags("Identity")
        .WithSummary("Add a coach who signed up in the coach app to the staff's gym")
        .WithDescription("Finds the coach by the phone or email they signed up with and adds them to the caller's gym. Their password stays their own. 404 `User.RegisteredCoachNotFound` when no coach has it, 409 when they work at another gym. Sending it again is fine.")
        .Produces<ApiResponse<Response>>(StatusCodes.Status200OK)
        .Produces<ApiResponse<object>>(StatusCodes.Status400BadRequest)
        .Produces<ApiResponse<object>>(StatusCodes.Status401Unauthorized)
        .Produces<ApiResponse<object>>(StatusCodes.Status404NotFound)
        .Produces<ApiResponse<object>>(StatusCodes.Status409Conflict)
        .RequireAuthorization("gym_staff");
    }

    private static async Task<IResult> HandleAsync(Request request, HttpContext http, ISender sender)
    {
        var ct = http.RequestAborted;
        if (!StaffGymScope.TryGetGymId(http.User, out var gymId))
            return ApiResults.Problem(StaffGymScope.Missing);

        var coach = await sender.Send(new LinkRegisteredTrainerCommand(gymId, request.Contact ?? string.Empty), ct);
        if (coach.IsFailure)
            return ApiResults.Problem(coach.Error);

        var listed = await sender.Send(new AddTrainerCommand(gymId, coach.Value.UserId, null, null), ct);
        return listed.IsSuccess || listed.Error == GymApp.Modules.Gyms.Domain.Errors.GymErrors.TrainerAlreadyAdded
            ? ApiResults.Ok(new Response(coach.Value.UserId, coach.Value.FirstName, coach.Value.LastName))
            : ApiResults.Problem(listed.Error);
    }
}
