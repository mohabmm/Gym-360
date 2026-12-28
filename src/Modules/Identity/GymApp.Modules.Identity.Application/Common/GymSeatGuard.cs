using GymApp.Common.Application.Errors;
using GymApp.Common.Domain;
using GymApp.Modules.Gyms.Shared;

namespace GymApp.Modules.Identity.Application.Common;

/// <summary>Refuses a new account when the gym's plan has no seat left for it, before the account exists.</summary>
public static class GymSeatGuard
{
    public static async Task<Result> EnsureFreeAsync(
        this IGymSeats seats, Guid gymId, GymSeat seat, CancellationToken cancellationToken) =>
        await seats.FindFullAsync(gymId, seat, cancellationToken) is { } full
            ? Result.Failure(PlanErrors.LimitExceeded(full.Resource, full.Taken, full.Limit))
            : Result.Success();
}
