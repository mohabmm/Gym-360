using GymApp.Common.Application.Messaging;
using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Modules.Gyms.Domain.Repositories;
using GymApp.Modules.Gyms.IntegrationEvents;

namespace GymApp.Modules.Gyms.Application.Commands.RecordCheckIn;

/// <summary>Puts a check-in on record and lets the other modules know; both are saved with the caller's unit of work.</summary>
internal sealed class CheckInRecorder
{
    private readonly ICheckInRepository _checkInRepository;
    private readonly IIntegrationEventPublisher _integrationEvents;

    public CheckInRecorder(ICheckInRepository checkInRepository, IIntegrationEventPublisher integrationEvents)
    {
        _checkInRepository = checkInRepository;
        _integrationEvents = integrationEvents;
    }

    public async Task AddAsync(CheckIn checkIn, CancellationToken cancellationToken)
    {
        await _checkInRepository.AddAsync(checkIn, cancellationToken);
        // The member's check-in streak is counted from these.
        _integrationEvents.Enqueue(new CheckInRecordedIntegrationEvent(checkIn.GymId, checkIn.MemberId, checkIn.CheckedInAt));
    }
}
