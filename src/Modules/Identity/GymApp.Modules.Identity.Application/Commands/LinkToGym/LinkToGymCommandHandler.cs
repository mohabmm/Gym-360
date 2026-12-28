using GymApp.Common.Application.Messaging;
using GymApp.Common.Application.Tenancy;
using GymApp.Common.Domain;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.Errors;
using GymApp.Modules.Identity.Domain.Repositories;

namespace GymApp.Modules.Identity.Application.Commands.LinkToGym;

/// <summary>
/// Tells whoever types a gym's code who adds them. Nobody gets in with the code alone: every member
/// can see it, and a coach account opens the gym's list of members. Reception adds members (they get
/// their member number there), and the gym adds its coaches and staff.
/// </summary>
internal sealed class LinkToGymCommandHandler : ICommandHandler<LinkToGymCommand>
{
    private readonly IUserRepository _userRepository;
    private readonly IGymRegistry _gymRegistry;

    public LinkToGymCommandHandler(IUserRepository userRepository, IGymRegistry gymRegistry)
    {
        _userRepository = userRepository;
        _gymRegistry = gymRegistry;
    }

    public async Task<Result> Handle(LinkToGymCommand request, CancellationToken cancellationToken)
    {
        var user = await _userRepository.GetByIdAsync(request.UserId, cancellationToken);
        if (user is null)
            return Result.Failure(UserErrors.NotFound(request.UserId));

        if (await _gymRegistry.FindByCodeAsync(request.GymCode, cancellationToken) is null)
            return Result.Failure(new Error("Gyms.GymCodeNotFound", $"No active gym matches code '{request.GymCode}'."));

        return Result.Failure(user.Role == UserRole.Trainee
            ? UserErrors.TraineeMustUseStaffCreate
            : UserErrors.MustBeAddedByGym);
    }
}
