using GymApp.Common.Application.Errors;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Gyms.Application.Contracts;
using GymApp.Modules.Gyms.Domain.ValueObjects;
using GymApp.Modules.Gyms.Shared;

namespace GymApp.Modules.Gyms.Application.Services;

/// <summary>
/// Enforces the plan's seat limits (members, trainers, staff) by comparing the
/// plan limit with the gym's current head count. A limit of 0 means unlimited.
/// </summary>
internal sealed class GymSeatLimitChecker : IGymSeats
{
    private readonly IGymPlanService _gymPlanService;
    private readonly IGymQueryService _gymQueryService;

    public GymSeatLimitChecker(IGymPlanService gymPlanService, IGymQueryService gymQueryService)
    {
        _gymPlanService = gymPlanService;
        _gymQueryService = gymQueryService;
    }

    public Task<Result> EnsureMemberSeatAsync(Guid gymId, CancellationToken cancellationToken) =>
        EnsureSeatAsync(gymId, GymSeat.Member, cancellationToken);

    public Task<Result> EnsureTrainerSeatAsync(Guid gymId, CancellationToken cancellationToken) =>
        EnsureSeatAsync(gymId, GymSeat.Trainer, cancellationToken);

    public Task<Result> EnsureStaffSeatAsync(Guid gymId, CancellationToken cancellationToken) =>
        EnsureSeatAsync(gymId, GymSeat.Staff, cancellationToken);

    private async Task<Result> EnsureSeatAsync(Guid gymId, GymSeat seat, CancellationToken cancellationToken) =>
        await FindFullAsync(gymId, seat, cancellationToken) is { } full
            ? Result.Failure(PlanErrors.LimitExceeded(full.Resource, full.Taken, full.Limit))
            : Result.Success();

    public async Task<FullSeats?> FindFullAsync(Guid gymId, GymSeat seat, CancellationToken cancellationToken = default)
    {
        var gym = new GymId(gymId);
        var seats = seat switch
        {
            GymSeat.Member => new FullSeats("members",
                await _gymQueryService.GetMemberCountAsync(gym, cancellationToken),
                await _gymPlanService.GetMemberLimitAsync(gymId, cancellationToken)),
            GymSeat.Trainer => new FullSeats("trainers",
                await _gymQueryService.GetTrainerCountAsync(gym, cancellationToken),
                await _gymPlanService.GetTrainerLimitAsync(gymId, cancellationToken)),
            _ => new FullSeats("staff",
                await _gymQueryService.GetStaffCountAsync(gym, cancellationToken),
                await _gymPlanService.GetStaffLimitAsync(gymId, cancellationToken)),
        };
        return seats.Limit > 0 && seats.Taken >= seats.Limit ? seats : null;
    }
}
