using GymApp.Common.Application.Messaging;
using GymApp.Modules.Gyms.IntegrationEvents;
using GymApp.Common.Domain;
using GymApp.Modules.Gyms.Domain.Errors;
using GymApp.Modules.Gyms.Domain.Repositories;
using GymApp.Modules.Gyms.Application.Abstractions;
using GymApp.Modules.Gyms.Domain.ValueObjects;

namespace GymApp.Modules.Gyms.Application.Commands.RemoveMember;

internal sealed class RemoveMemberCommandHandler : ICommandHandler<RemoveMemberCommand>
{
    private readonly IGymRepository _gymRepository;
    private readonly IGymsUnitOfWork _unitOfWork;
    private readonly IIntegrationEventPublisher _integrationEvents;

    public RemoveMemberCommandHandler(
        IGymRepository gymRepository,
        IGymsUnitOfWork unitOfWork,
        IIntegrationEventPublisher integrationEvents)
    {
        _gymRepository = gymRepository;
        _unitOfWork = unitOfWork;
        _integrationEvents = integrationEvents;
    }

    public async Task<Result> Handle(RemoveMemberCommand request, CancellationToken cancellationToken)
    {
        var gym = await _gymRepository.GetByIdAsync(request.GymId, cancellationToken);
        if (gym is null)
            return Result.Failure(GymErrors.NotFound);

        var result = gym.RemoveMember(new MemberId(request.MemberId));
        if (result.IsFailure)
            return result;

        _gymRepository.Update(gym);

        // Their account has to let go of the gym too, or no other gym can ever add them.
        _integrationEvents.Enqueue(new MemberRemovedFromGymIntegrationEvent(request.GymId, request.MemberId));

        await _unitOfWork.SaveChangesAsync(cancellationToken);

        return Result.Success();
    }
}
