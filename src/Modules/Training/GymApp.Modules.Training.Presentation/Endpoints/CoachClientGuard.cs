using GymApp.Common.Presentation;
using GymApp.Modules.Training.Application.Queries.IsCoachOfClient;
using MediatR;
using Microsoft.AspNetCore.Http;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Modules.Training.Presentation.Endpoints;

/// <summary>
/// A coach may assign workouts and programs, or switch on remote mode, only for their own
/// clients (an active package with them, free sessions included), the same rule training
/// plans already use. Before this any signed-in user could do it for anyone, a member for
/// themselves included.
/// </summary>
internal static class CoachClientGuard
{
    /// <summary>The coach (signed-in user), the gym named in the request body, and the member.</summary>
    internal sealed record CoachClientPair(Guid TrainerId, Guid RequestGymId, Guid ClientId);

    public static async Task<IResult?> ForbidUnlessCoachOfAsync(HttpContext httpContext, CoachClientPair pair)
    {
        // The token's gym wins over the body's.
        var gymId = CallerContext.TryGetGymId(httpContext, out var tokenGymId) ? tokenGymId : pair.RequestGymId;
        var sender = httpContext.RequestServices.GetRequiredService<ISender>();
        var isCoach = await sender.Send(
            new IsCoachOfClientQuery(pair.TrainerId, gymId, pair.ClientId), httpContext.RequestAborted);

        return isCoach.IsSuccess && isCoach.Value
            ? null
            : ApiResults.Problem("FORBIDDEN", "This member is not one of your clients.", StatusCodes.Status403Forbidden);
    }
}
