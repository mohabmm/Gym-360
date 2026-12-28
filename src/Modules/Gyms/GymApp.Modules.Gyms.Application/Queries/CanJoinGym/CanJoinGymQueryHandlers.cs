using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Gyms.Application.Commands.AddStaff;
using GymApp.Modules.Gyms.Application.Services;
using GymApp.Modules.Gyms.Domain.Errors;
using GymApp.Modules.Gyms.Domain.Repositories;

namespace GymApp.Modules.Gyms.Application.Queries.CanJoinGym;

internal sealed class CanAddMemberQueryHandler : IQueryHandler<CanAddMemberQuery, bool>
{
    private readonly GymSeatLimitChecker _seatLimits;
    private readonly IGymRepository _gyms;

    public CanAddMemberQueryHandler(GymSeatLimitChecker seatLimits, IGymRepository gyms) =>
        (_seatLimits, _gyms) = (seatLimits, gyms);

    public async Task<Result<bool>> Handle(CanAddMemberQuery request, CancellationToken cancellationToken)
    {
        var gym = await _gyms.GetByIdAsync(request.GymId, cancellationToken);
        if (gym is null)
            return Result.Failure<bool>(GymErrors.NotFound);

        var open = gym.EnsureOpen();
        return open.IsFailure
            ? Result.Failure<bool>(open.Error)
            : (await _seatLimits.EnsureMemberSeatAsync(request.GymId, cancellationToken)).AsYes();
    }
}

internal sealed class CanAddStaffQueryHandler : IQueryHandler<CanAddStaffQuery, bool>
{
    private readonly GymSeatLimitChecker _seatLimits;
    private readonly IGymRepository _gyms;

    public CanAddStaffQueryHandler(GymSeatLimitChecker seatLimits, IGymRepository gyms) =>
        (_seatLimits, _gyms) = (seatLimits, gyms);

    public async Task<Result<bool>> Handle(CanAddStaffQuery request, CancellationToken cancellationToken)
    {
        if (await _gyms.GetByIdAsync(request.GymId, cancellationToken) is null)
            return Result.Failure<bool>(GymErrors.NotFound);

        var role = StaffRoleName.Read(request.Role);
        return role.IsFailure
            ? Result.Failure<bool>(role.Error)
            : (await _seatLimits.EnsureStaffSeatAsync(request.GymId, cancellationToken)).AsYes();
    }
}

internal static class SeatAnswer
{
    public static Result<bool> AsYes(this Result seat) => seat.IsSuccess ? Result.Success(true) : Result.Failure<bool>(seat.Error);
}
