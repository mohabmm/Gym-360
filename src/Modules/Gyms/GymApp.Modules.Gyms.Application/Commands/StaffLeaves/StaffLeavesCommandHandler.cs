using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Gyms.Application.Abstractions;
using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Modules.Gyms.Domain.Enums;
using GymApp.Modules.Gyms.Domain.Errors;
using GymApp.Modules.Gyms.Domain.Repositories;
using GymApp.Modules.Gyms.IntegrationEvents;
using GymApp.Modules.Identity.Shared;

namespace GymApp.Modules.Gyms.Application.Commands.StaffLeaves;

/// <summary>
/// The job and the event are saved together; the person's sign-in is then ended straight away, so a
/// phone still signed in stops on its next request. Were that to fail, the event does it.
/// </summary>
internal sealed class StaffLeavesCommandHandler : ICommandHandler<StaffLeavesCommand>
{
    private readonly IStaffRoleRepository _staff;
    private readonly IGymsUnitOfWork _unitOfWork;
    private readonly IIntegrationEventPublisher _events;
    private readonly IGymJobs _jobs;

    public StaffLeavesCommandHandler(
        IStaffRoleRepository staff, IGymsUnitOfWork unitOfWork, IIntegrationEventPublisher events, IGymJobs jobs)
    {
        _staff = staff;
        _unitOfWork = unitOfWork;
        _events = events;
        _jobs = jobs;
    }

    public async Task<Result> Handle(StaffLeavesCommand request, CancellationToken cancellationToken)
    {
        if (request.UserId == request.By.UserId)
            return Result.Failure(GymErrors.CannotLetGoOfYourself);

        var role = await _staff.GetByUserAndGymAsync(request.UserId, request.GymId, cancellationToken);
        if (role is null)
            return await SayTheyLeftBeforeAsync(request, cancellationToken);

        if (!MayLetGo(request.By, role))
            return Result.Failure(GymErrors.CannotLetGo);

        var leftAt = DateTime.UtcNow;
        _staff.Remove(role);
        _events.Enqueue(new StaffLeftGymIntegrationEvent(request.GymId, request.UserId, leftAt));
        await _unitOfWork.SaveChangesAsync(cancellationToken);
        await _jobs.EndAsync(new EndedJob(new WorkerAtGym(request.GymId, request.UserId), leftAt), cancellationToken);
        return Result.Success();
    }

    private static bool MayLetGo(LetGoBy by, StaffRole role) =>
        role.Role == StaffRoleType.Receptionist || (by.IsOwner && role.Role == StaffRoleType.Manager);

    // Pressed again, or the first answer was lost on the way.
    private async Task<Result> SayTheyLeftBeforeAsync(StaffLeavesCommand request, CancellationToken cancellationToken) =>
        await _jobs.HasWorkedAtAsync(new WorkerAtGym(request.GymId, request.UserId), GymJob.Any, cancellationToken)
            ? Result.Success()
            : Result.Failure(GymErrors.StaffNotFound);
}
