using GymApp.Common.Application.Messaging;
using GymApp.Common.Application.Tenancy;
using GymApp.Common.Domain;
using GymApp.Modules.Identity.Application.Abstractions;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.Errors;
using GymApp.Modules.Identity.Domain.Repositories;
using GymApp.Modules.Identity.IntegrationEvents;

namespace GymApp.Modules.Identity.Application.Commands.LinkToGym;

internal sealed class LinkToGymCommandHandler : ICommandHandler<LinkToGymCommand>
{
    private readonly IUserRepository _userRepository;
    private readonly IIdentityUnitOfWork _unitOfWork;
    private readonly IGymRegistry _gymRegistry;
    private readonly IIntegrationEventPublisher _integrationEvents;

    public LinkToGymCommandHandler(
        IUserRepository userRepository,
        IIdentityUnitOfWork unitOfWork,
        IGymRegistry gymRegistry,
        IIntegrationEventPublisher integrationEvents)
    {
        _userRepository = userRepository;
        _unitOfWork = unitOfWork;
        _gymRegistry = gymRegistry;
        _integrationEvents = integrationEvents;
    }

    public async Task<Result> Handle(LinkToGymCommand request, CancellationToken cancellationToken)
    {
        var user = await _userRepository.GetByIdAsync(request.UserId, cancellationToken);
        if (user is null)
            return Result.Failure(UserErrors.NotFound(request.UserId));

        var registration = await _gymRegistry.FindByCodeAsync(request.GymCode, cancellationToken);
        if (registration is null)
            return Result.Failure(new Error("Gyms.GymCodeNotFound", $"No active gym matches code '{request.GymCode}'."));

        // Only a coach joins by the gym's code. Members go through reception, which gives them their
        // member number. Desk staff and owners are added by the gym: anyone who has seen the code
        // could otherwise open the gym's data with an old staff account.
        if (user.Role != UserRole.Trainer)
            return Result.Failure(user.Role == UserRole.Trainee
                ? UserErrors.TraineeMustUseStaffCreate
                : UserErrors.MustBeAddedByGym);

        var link = user.LinkToGym(registration.GymId, UserRole.Trainer, section: null, memberNumber: null);
        if (link.IsFailure)
            return Result.Failure(link.Error);

        _userRepository.Update(user);

        // Keep the Gym aggregate's TrainerIds in sync for self-linked trainers.
        _integrationEvents.Enqueue(new UserLinkedToGymIntegrationEvent(
            user.Id, registration.GymId, UserRole.Trainer.ToString()));

        await _unitOfWork.SaveChangesAsync(cancellationToken);
        return Result.Success();
    }
}
