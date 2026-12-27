using GymApp.Modules.Gyms.IntegrationEvents;
using GymApp.Modules.Identity.Application.Abstractions;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.Repositories;
using MediatR;

namespace GymApp.Modules.Identity.Application.IntegrationEvents;

/// <summary>
/// A member the gym removed is free to join another gym. Before, only the gym's own list changed:
/// their account stayed tied to the old gym, and every other gym was told they are still active there.
/// </summary>
internal sealed class MemberRemovedFromGymIntegrationEventHandler
    : INotificationHandler<MemberRemovedFromGymIntegrationEvent>
{
    private readonly IUserRepository _userRepository;
    private readonly IIdentityUnitOfWork _unitOfWork;

    public MemberRemovedFromGymIntegrationEventHandler(IUserRepository userRepository, IIdentityUnitOfWork unitOfWork)
    {
        _userRepository = userRepository;
        _unitOfWork = unitOfWork;
    }

    public async Task Handle(MemberRemovedFromGymIntegrationEvent n, CancellationToken ct)
    {
        var user = await _userRepository.GetByIdAsync(n.MemberId, ct);
        if (user is null)
            return;

        user.LeaveGym(n.GymId, UserRole.Trainee);
        await _unitOfWork.SaveChangesAsync(ct);
    }
}
