using GymApp.Common.Domain;
using GymApp.Modules.Gyms.Application.Commands.ApproveGym;
using GymApp.Modules.Gyms.IntegrationEvents;
using GymApp.Modules.Gyms.Domain.Enums;
using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Modules.Gyms.Domain.Errors;
using GymApp.Modules.Gyms.Domain.Repositories;
using GymApp.Modules.Gyms.Domain.ValueObjects;
using GymApp.Modules.Gyms.Application.Abstractions;
using GymApp.Common.Application.Messaging;

namespace GymApp.Tests.Application.Gyms;

public class ApproveGymCommandHandlerTests
{
    private readonly IGymRepository _gymRepository = Substitute.For<IGymRepository>();
    private readonly IGymsUnitOfWork _unitOfWork = Substitute.For<IGymsUnitOfWork>();
    private readonly IIntegrationEventPublisher _integrationEvents = Substitute.For<IIntegrationEventPublisher>();
    private readonly ApproveGymCommandHandler _sut;

    public ApproveGymCommandHandlerTests()
    {
        _sut = new ApproveGymCommandHandler(_gymRepository, _unitOfWork, _integrationEvents);
    }

    private static Gym CreatePendingGym()
    {
        var address = new Address("123 Main St", "Cairo", "Cairo", "Egypt", "12345", null, null);
        var contact = new ContactInfo("gym@example.com", "+201234567890", null);
        var gymCode = GymCode.Generate();
        return Gym.Create(
            Guid.NewGuid(),
            new GymDetails
            {
                Name = "Test Gym",
                Description = "Description",
                Address = address,
                ContactInfo = contact,
                GymCode = gymCode
            });
    }

    [Fact]
    public async Task Handle_PendingGym_ApprovesSuccessfully()
    {
        // Arrange
        var gymId = Guid.NewGuid();
        var gym = CreatePendingGym();
        _gymRepository.GetByIdAsync(gymId, Arg.Any<CancellationToken>()).Returns(gym);

        var command = new ApproveGymCommand(gymId);

        // Act
        var result = await _sut.Handle(command, CancellationToken.None);

        // Assert
        result.IsSuccess.Should().BeTrue();
        gym.Status.Should().Be(GymStatus.Active);
        _gymRepository.Received(1).Update(gym);
        // This is what puts the gym on a plan and lets the owner in.
        _integrationEvents.Received(1).Enqueue(new GymApprovedIntegrationEvent(gym.Id, gym.OwnerId));
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Handle_GymNotFound_ReturnsFailure()
    {
        // Arrange
        var gymId = Guid.NewGuid();
        _gymRepository.GetByIdAsync(gymId, Arg.Any<CancellationToken>())
            .Returns((Gym?)null);

        var command = new ApproveGymCommand(gymId);

        // Act
        var result = await _sut.Handle(command, CancellationToken.None);

        // Assert
        result.IsFailure.Should().BeTrue();
        result.Error.Code.Should().Be(GymErrors.NotFound.Code);
    }
}
