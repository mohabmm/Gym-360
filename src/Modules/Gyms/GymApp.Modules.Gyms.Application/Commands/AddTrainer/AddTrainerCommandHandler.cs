using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Modules.Gyms.Domain.Enums;
using GymApp.Modules.Gyms.Domain.Errors;
using GymApp.Modules.Gyms.Domain.Repositories;
using GymApp.Modules.Gyms.Application.Abstractions;
using GymApp.Modules.Gyms.Application.Services;
using GymApp.Modules.Gyms.IntegrationEvents;
using GymApp.Modules.Gyms.Domain.ValueObjects;

namespace GymApp.Modules.Gyms.Application.Commands.AddTrainer;

internal sealed class AddTrainerCommandHandler : ICommandHandler<AddTrainerCommand>
{
    private readonly IGymRepository _gymRepository;
    private readonly GymSeatLimitChecker _seatLimits;
    private readonly IGymTrainerRequestRepository _trainerRequestRepository;
    private readonly IGymsUnitOfWork _unitOfWork;
    private readonly IIntegrationEventPublisher _integrationEvents;

    public AddTrainerCommandHandler(
        IGymRepository gymRepository,
        GymSeatLimitChecker seatLimits,
        IGymTrainerRequestRepository trainerRequestRepository,
        IGymsUnitOfWork unitOfWork,
        IIntegrationEventPublisher integrationEvents)
    {
        _gymRepository = gymRepository;
        _seatLimits = seatLimits;
        _trainerRequestRepository = trainerRequestRepository;
        _unitOfWork = unitOfWork;
        _integrationEvents = integrationEvents;
    }

    public async Task<Result> Handle(AddTrainerCommand request, CancellationToken cancellationToken)
    {
        var gym = await _gymRepository.GetByIdAsync(request.GymId, cancellationToken);
        if (gym is null)
            return Result.Failure(GymErrors.NotFound);

        var joinRequest = await _trainerRequestRepository.GetAsync(
            request.GymId, request.TrainerId, cancellationToken);

        // A new coach's account puts them on the list by itself (UserLinkedToGymIntegrationEventHandler),
        // sometimes before this call: with no join request yet, or one from before they left, this is
        // still their adding. An error here would hide the coach's first password from the desk for good.
        var trainerId = new TrainerId(request.TrainerId);
        var listedByTheirAccount = joinRequest is not { Status: TrainerRequestStatus.Approved } && gym.TrainerIds.Contains(trainerId);
        if (!listedByTheirAccount)
        {
            var listed = await PutOnListAsync(gym, trainerId, cancellationToken);
            if (listed.IsFailure)
                return listed;
        }

        await ApproveTrainerRequestAsync(joinRequest, request, cancellationToken);

        _gymRepository.Update(gym);

        _integrationEvents.Enqueue(
            new TrainerAddedToGymIntegrationEvent(request.GymId, request.TrainerId));

        await _unitOfWork.SaveChangesAsync(cancellationToken);

        return Result.Success();
    }

    private async Task<Result> PutOnListAsync(Gym gym, TrainerId trainerId, CancellationToken cancellationToken)
    {
        var seat = await _seatLimits.EnsureTrainerSeatAsync(gym.Id, cancellationToken);
        return seat.IsFailure ? seat : gym.AddTrainer(trainerId);
    }

    // Adding a trainer directly also approves (or creates an approved) join request,
    // carrying over any bio/specializations supplied with the command.
    private async Task ApproveTrainerRequestAsync(
        GymTrainerRequest? existingRequest, AddTrainerCommand request, CancellationToken cancellationToken)
    {
        if (existingRequest is null)
        {
            var approvedRequest = GymTrainerRequest.CreateApproved(request.GymId, request.TrainerId);
            ApplyProfileUpdate(approvedRequest, request);
            await _trainerRequestRepository.AddAsync(approvedRequest, cancellationToken);
            return;
        }

        var wasApproved = existingRequest.Status == TrainerRequestStatus.Approved;
        if (wasApproved && !HasProfileUpdate(request))
            return;

        // Also covers a coach who was removed earlier: their old request is Rejected and
        // must not stay that way once staff add them back.
        existingRequest.ApproveDirectly();
        ApplyProfileUpdate(existingRequest, request);
        _trainerRequestRepository.Update(existingRequest);
    }

    private static bool HasProfileUpdate(AddTrainerCommand request) =>
        request.Bio is not null || request.Specializations is not null;

    private static void ApplyProfileUpdate(GymTrainerRequest trainerRequest, AddTrainerCommand request)
    {
        if (HasProfileUpdate(request))
            trainerRequest.UpdateProfile(request.Specializations, request.Bio);
    }
}
