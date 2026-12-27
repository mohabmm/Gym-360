using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Gyms.Application.Abstractions;
using GymApp.Modules.Gyms.Application.Commands.AddTrainer;
using GymApp.Modules.Gyms.Application.Contracts;
using GymApp.Modules.Gyms.IntegrationEvents;
using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Modules.Gyms.Domain.Enums;
using GymApp.Modules.Gyms.Domain.Errors;
using GymApp.Modules.Gyms.Domain.Repositories;
using GymApp.Modules.Gyms.Domain.ValueObjects;
using GymApp.Common.Application.Messaging;
using GymApp.Modules.Gyms.Application.Services;

namespace GymApp.Tests.Application.Gyms;

public class AddTrainerCommandHandlerTests
{
    private readonly IGymRepository _gymRepository = Substitute.For<IGymRepository>();
    private readonly IGymPlanService _planService = Substitute.For<IGymPlanService>();
    private readonly IGymQueryService _queryService = Substitute.For<IGymQueryService>();
    private readonly IGymTrainerRequestRepository _trainerRequestRepository = Substitute.For<IGymTrainerRequestRepository>();
    private readonly IGymsUnitOfWork _unitOfWork = Substitute.For<IGymsUnitOfWork>();
    private readonly IIntegrationEventPublisher _integrationEvents = Substitute.For<IIntegrationEventPublisher>();
    private readonly AddTrainerCommandHandler _sut;

    public AddTrainerCommandHandlerTests()
    {
        _planService.GetTrainerLimitAsync(Arg.Any<Guid>(), Arg.Any<CancellationToken>()).Returns(0);
        _queryService.GetTrainerCountAsync(Arg.Any<GymId>(), Arg.Any<CancellationToken>()).Returns(0);
        _trainerRequestRepository.GetAsync(Arg.Any<Guid>(), Arg.Any<Guid>(), Arg.Any<CancellationToken>())
            .Returns((GymTrainerRequest?)null);
        _sut = new AddTrainerCommandHandler(
            _gymRepository, new GymSeatLimitChecker(_planService, _queryService), _trainerRequestRepository, _unitOfWork, _integrationEvents);
    }

    private static Gym CreateActiveGym(Guid gymId)
    {
        var address = new Address("123 Main St", "Cairo", "Cairo", "Egypt", "12345", null, null);
        var contact = new ContactInfo("gym@example.com", "+201234567890", null);
        var gym = Gym.Create(
            gymId,
            new GymDetails
            {
                Name = "Test Gym",
                Description = "Description",
                Address = address,
                ContactInfo = contact,
                GymCode = GymCode.Generate()
            });
        gym.Approve();
        return gym;
    }

    [Fact]
    public async Task Handle_WithBioAndSpecializations_PersistsThemOnNewRequest()
    {
        var gymId = Guid.NewGuid();
        var trainerId = Guid.NewGuid();
        _gymRepository.GetByIdAsync(gymId, Arg.Any<CancellationToken>()).Returns(CreateActiveGym(gymId));

        GymTrainerRequest? captured = null;
        await _trainerRequestRepository.AddAsync(
            Arg.Do<GymTrainerRequest>(r => captured = r), Arg.Any<CancellationToken>());

        var command = new AddTrainerCommand(
            gymId, trainerId,
            Bio: "  Strength coach. 10 years.  ",
            Specializations: new[] { "Strength", "strength", " HIIT ", "" });

        var result = await _sut.Handle(command, CancellationToken.None);

        result.IsSuccess.Should().BeTrue();
        captured.Should().NotBeNull();
        captured!.Bio.Should().Be("Strength coach. 10 years.");
        captured.Specializations.Should().BeEquivalentTo(new[] { "Strength", "HIIT" });
        captured.Status.Should().Be(TrainerRequestStatus.Approved);
    }

    [Fact]
    public async Task Handle_WithoutProfile_DoesNotInvokeUpdateProfile()
    {
        var gymId = Guid.NewGuid();
        var trainerId = Guid.NewGuid();
        _gymRepository.GetByIdAsync(gymId, Arg.Any<CancellationToken>()).Returns(CreateActiveGym(gymId));

        GymTrainerRequest? captured = null;
        await _trainerRequestRepository.AddAsync(
            Arg.Do<GymTrainerRequest>(r => captured = r), Arg.Any<CancellationToken>());

        var command = new AddTrainerCommand(gymId, trainerId);

        var result = await _sut.Handle(command, CancellationToken.None);

        result.IsSuccess.Should().BeTrue();
        captured!.Bio.Should().BeNull();
        captured.Specializations.Should().BeEmpty();
        // Saved, and announced so the coach's account is linked to the gym and they can sign in to it.
        _integrationEvents.Received(1).Enqueue(new TrainerAddedToGymIntegrationEvent(gymId, trainerId));
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Handle_SpecializationsOnly_ReachAnAlreadyApprovedCoach()
    {
        var gymId = Guid.NewGuid();
        _gymRepository.GetByIdAsync(gymId, Arg.Any<CancellationToken>()).Returns(CreateActiveGym(gymId));
        var approved = GymTrainerRequest.CreateApproved(gymId, Guid.NewGuid());
        _trainerRequestRepository.GetAsync(gymId, approved.TrainerId, Arg.Any<CancellationToken>()).Returns(approved);

        await _sut.Handle(
            new AddTrainerCommand(gymId, approved.TrainerId, Specializations: new[] { "Boxing" }), CancellationToken.None);

        approved.Specializations.Should().Equal("Boxing");
        _trainerRequestRepository.Received(1).Update(approved);
    }

    [Fact]
    public async Task Handle_PendingRequestExists_ApprovesAndUpdatesProfile()
    {
        var gymId = Guid.NewGuid();
        var trainerId = Guid.NewGuid();
        _gymRepository.GetByIdAsync(gymId, Arg.Any<CancellationToken>()).Returns(CreateActiveGym(gymId));

        var existing = GymTrainerRequest.CreatePending(gymId, trainerId);
        _trainerRequestRepository
            .GetAsync(gymId, trainerId, Arg.Any<CancellationToken>())
            .Returns(existing);

        var command = new AddTrainerCommand(
            gymId, trainerId,
            Bio: "Yoga.",
            Specializations: new[] { "Yoga" });

        var result = await _sut.Handle(command, CancellationToken.None);

        result.IsSuccess.Should().BeTrue();
        existing.Status.Should().Be(TrainerRequestStatus.Approved);
        existing.Bio.Should().Be("Yoga.");
        existing.Specializations.Should().ContainSingle().Which.Should().Be("Yoga");
        await _trainerRequestRepository.DidNotReceive().AddAsync(Arg.Any<GymTrainerRequest>(), Arg.Any<CancellationToken>());
        _trainerRequestRepository.Received(1).Update(existing);
    }

    [Fact]
    public async Task Handle_BioOnly_PreservesExistingSpecializations()
    {
        var gymId = Guid.NewGuid();
        var trainerId = Guid.NewGuid();
        _gymRepository.GetByIdAsync(gymId, Arg.Any<CancellationToken>()).Returns(CreateActiveGym(gymId));

        var existing = GymTrainerRequest.CreateApproved(gymId, trainerId);
        existing.UpdateProfile(new[] { "Powerlifting" }, "old bio");
        _trainerRequestRepository
            .GetAsync(gymId, trainerId, Arg.Any<CancellationToken>())
            .Returns(existing);

        var command = new AddTrainerCommand(gymId, trainerId, Bio: "new bio");

        var result = await _sut.Handle(command, CancellationToken.None);

        result.IsSuccess.Should().BeTrue();
        existing.Bio.Should().Be("new bio");
        existing.Specializations.Should().ContainSingle().Which.Should().Be("Powerlifting");
    }

    // Removing a coach leaves their join request Rejected. Adding them back used to leave it
    // Rejected (the refused Rejected -> Approved transition was silently ignored).
    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public async Task Handle_ReAddingRemovedCoach_LeavesTheRequestApproved(bool withProfile)
    {
        var gymId = Guid.NewGuid();
        var trainerId = Guid.NewGuid();
        _gymRepository.GetByIdAsync(gymId, Arg.Any<CancellationToken>()).Returns(CreateActiveGym(gymId));

        var existing = GymTrainerRequest.CreatePending(gymId, trainerId);
        existing.Reject();
        _trainerRequestRepository
            .GetAsync(gymId, trainerId, Arg.Any<CancellationToken>())
            .Returns(existing);

        var command = withProfile
            ? new AddTrainerCommand(gymId, trainerId, Bio: "Back again.")
            : new AddTrainerCommand(gymId, trainerId);

        var result = await _sut.Handle(command, CancellationToken.None);

        result.IsSuccess.Should().BeTrue();
        existing.Status.Should().Be(TrainerRequestStatus.Approved);
        existing.Bio.Should().Be(withProfile ? "Back again." : null);
        _trainerRequestRepository.Received(1).Update(existing);
        await _trainerRequestRepository.DidNotReceive().AddAsync(Arg.Any<GymTrainerRequest>(), Arg.Any<CancellationToken>());
    }

    // A coach's new account puts them on the gym's list by itself within seconds. When that came
    // first, the desk's own "add" said "already added" and hid the coach's first password.
    [Fact]
    public async Task A_new_coach_already_put_on_the_list_by_their_account_is_added_without_an_error()
    {
        var (gym, coach) = (CreateActiveGym(Guid.NewGuid()), Guid.NewGuid());
        gym.AddTrainer(new TrainerId(coach));
        _gymRepository.GetByIdAsync(gym.Id, Arg.Any<CancellationToken>()).Returns(gym);

        (await _sut.Handle(new AddTrainerCommand(gym.Id, coach), CancellationToken.None)).IsSuccess.Should().BeTrue();

        await _trainerRequestRepository.Received(1).AddAsync(
            Arg.Is<GymTrainerRequest>(r => r.TrainerId == coach && r.Status == TrainerRequestStatus.Approved), Arg.Any<CancellationToken>());
        gym.TrainerIds.Should().ContainSingle();
    }

    [Fact]
    public async Task A_coach_the_gym_already_added_is_still_said_to_be_there()
    {
        var (gym, coach) = (CreateActiveGym(Guid.NewGuid()), Guid.NewGuid());
        gym.AddTrainer(new TrainerId(coach));
        _gymRepository.GetByIdAsync(gym.Id, Arg.Any<CancellationToken>()).Returns(gym);
        _trainerRequestRepository.GetAsync(gym.Id, coach, Arg.Any<CancellationToken>()).Returns(GymTrainerRequest.CreateApproved(gym.Id, coach));

        (await _sut.Handle(new AddTrainerCommand(gym.Id, coach), CancellationToken.None)).Error.Should().Be(GymErrors.TrainerAlreadyAdded);
    }
}
