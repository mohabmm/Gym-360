using GymApp.Common.Presentation;
using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Gyms.Application.Commands.TrainerLeaves;
using MediatR;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;

namespace GymApp.Modules.Gyms.Presentation.Endpoints;

internal sealed class TrainerLeavesEndpoint : IEndpoint
{
    internal sealed record Client(Guid MemberId, Guid TrainerId);

    /// <param name="ToTrainerId">Takes every client not named in <paramref name="Clients"/>.</param>
    /// <param name="WithoutCoach">Clients nobody was picked for may wait for a coach.</param>
    internal sealed record Request(Guid? ToTrainerId = null, IReadOnlyList<Client>? Clients = null, bool WithoutCoach = false);

    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        app.MapPost("api/v1/gyms/{gymId:guid}/trainers/{trainerId:guid}/leave",
            async (Guid gymId, Guid trainerId, Request request, ISender sender) =>
        {
            var result = await sender.Send(new TrainerLeavesCommand(gymId, trainerId, Read(request)));

            return result.IsSuccess
                ? Results.Ok(new ApiResponse<object>(null))
                : ApiResults.Problem(result.Error);
        })
        .WithTags("Gyms")
        .WithSummary("A coach no longer works at the gym, and who goes on with the clients")
        .WithDescription("Ends the coach's access at once, on phones still signed in too, and frees the account for another gym. The sessions each client has left go to the coach named for them, or to `toTrainerId`: nothing is sold, and money and counts stay. 409 `Gyms.ClientsNeedACoach.Conflict` when a client has nobody and `withoutCoach` is not set. For a coach who left before, it hands over the clients still waiting. Sending it again is fine.")
        .Produces<ApiResponse<object>>(200)
        .Produces<ApiResponse<object>>(400)
        .Produces<ApiResponse<object>>(401)
        .Produces<ApiResponse<object>>(403)
        .Produces<ApiResponse<object>>(404)
        .Produces<ApiResponse<object>>(409)
        .RequireAuthorization()
        .RequireTrainerRosterAccess(TrainerRosterAction.Decide);
    }

    private static ClientsGoTo Read(Request request) => new()
    {
        Everybody = request.ToTrainerId,
        Named = (request.Clients ?? []).Select(c => new ClientMove(c.MemberId, c.TrainerId)).ToList(),
        MayWait = request.WithoutCoach
    };
}
