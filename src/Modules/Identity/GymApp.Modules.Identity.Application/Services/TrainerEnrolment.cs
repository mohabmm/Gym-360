using GymApp.Common.Domain;
using GymApp.Modules.Gyms.Shared;
using GymApp.Modules.Identity.Application.Abstractions;
using GymApp.Modules.Identity.Application.Common;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.Repositories;

namespace GymApp.Modules.Identity.Application.Services;

/// <summary>
/// Ties a coach who has an account already to a gym. Their password is theirs and stays as it is: any
/// gym could take over a coach of another one just by typing their phone.
/// </summary>
internal sealed class TrainerEnrolment
{
    private readonly IUserRepository _users;
    private readonly IIdentityUnitOfWork _unitOfWork;
    private readonly IGymSeats _seats;

    public TrainerEnrolment(IUserRepository users, IIdentityUnitOfWork unitOfWork, IGymSeats seats)
    {
        _users = users;
        _unitOfWork = unitOfWork;
        _seats = seats;
    }

    public Task<Result> EnsureSeatAsync(Guid gymId, CancellationToken cancellationToken) =>
        _seats.EnsureFreeAsync(gymId, GymSeat.Trainer, cancellationToken);

    /// <summary>Fine when they are this gym's coach already.</summary>
    public async Task<Result> LinkAsync(User coach, Guid gymId, CancellationToken cancellationToken)
    {
        if (WorksAt(coach, gymId))
            return Result.Success();

        var seat = await EnsureSeatAsync(gymId, cancellationToken);
        if (seat.IsFailure)
            return seat;

        var link = coach.LinkToGym(new() { GymId = gymId, Role = UserRole.Trainer });
        if (link.IsFailure)
            return link;

        _users.Update(coach);
        await _unitOfWork.SaveChangesAsync(cancellationToken);
        return Result.Success();
    }

    public static bool WorksAt(User coach, Guid gymId) =>
        coach.GymMemberships.Any(m => m.IsActiveAs(gymId, UserRole.Trainer));
}
