using GymApp.Modules.Gamification.IntegrationEvents;
using GymApp.Common.Application.Messaging;
using GymApp.Modules.Billing.Shared;
using GymApp.Common.Application.Errors;
using GymApp.Common.Domain;
using GymApp.Modules.Gamification.Application.Commands.SubmitTrainerRating;
using GymApp.Modules.Gamification.Domain.Entities;
using GymApp.Modules.Gamification.Domain.Errors;
using GymApp.Modules.Gamification.Domain.Repositories;
using GymApp.Modules.Gamification.Application.Abstractions;
using GymApp.Modules.Gamification.Domain.ValueObjects;

namespace GymApp.Tests.Application.Gamification;

public class SubmitTrainerRatingCommandHandlerTests
{
    private readonly ITrainerRatingRepository _ratingRepository = Substitute.For<ITrainerRatingRepository>();
    private readonly ITrainerPublicProfileRepository _profileRepository = Substitute.For<ITrainerPublicProfileRepository>();
    private readonly IGymPlanService _gymPlanService = Substitute.For<IGymPlanService>();
    private readonly ITrainerAssignmentLookup _assignments = Substitute.For<ITrainerAssignmentLookup>();
    private readonly IIntegrationEventPublisher _events = Substitute.For<IIntegrationEventPublisher>();
    private readonly IGamificationUnitOfWork _unitOfWork = Substitute.For<IGamificationUnitOfWork>();
    private readonly SubmitTrainerRatingCommandHandler _sut;

    public SubmitTrainerRatingCommandHandlerTests()
    {
        _sut = new SubmitTrainerRatingCommandHandler(
            _ratingRepository,
            _profileRepository,
            new RatingGate(_gymPlanService, _assignments),
            _events,
            _unitOfWork);
        _assignments.IsClientOfTrainerAsync(default, default, default).ReturnsForAnyArgs(true);
        _ratingRepository.GetStarTotalsAsync(default, default).ReturnsForAnyArgs(StarTotals.None);
    }

    private static SubmitTrainerRatingCommand CreateValidCommand(Guid? gymId = null) =>
        new(
            GymId: gymId ?? Guid.NewGuid(),
            TrainerId: Guid.NewGuid(),
            ClientId: Guid.NewGuid(),
            SessionId: Guid.NewGuid(),
            Stars: 5,
            Comment: "Great session!");

    [Fact]
    public async Task Handle_FeatureEnabled_SubmitsRating()
    {
        // Arrange
        var command = CreateValidCommand();
        _gymPlanService.IsFeatureEnabledAsync(command.GymId, "trainer_ratings", Arg.Any<CancellationToken>())
            .Returns(true);
        _gymPlanService.GetPlanCodeAsync(command.GymId, Arg.Any<CancellationToken>())
            .Returns("pro");
        _ratingRepository.GetBySessionAsync(command.SessionId, Arg.Any<CancellationToken>())
            .Returns((TrainerRating?)null);
        _profileRepository.GetByTrainerAndGymAsync(command.TrainerId, command.GymId, Arg.Any<CancellationToken>())
            .Returns((TrainerPublicProfile?)null);

        // Act
        var result = await _sut.Handle(command, CancellationToken.None);

        // Assert
        result.IsSuccess.Should().BeTrue();
        result.Value.Should().NotBeEmpty();
        await _ratingRepository.Received(1).AddAsync(
            Arg.Is<TrainerRating>(r => r.Stars == 5 && r.TrainerId == command.TrainerId && r.ClientId == command.ClientId && r.SessionId == command.SessionId),
            Arg.Any<CancellationToken>());
        await _profileRepository.Received(1).AddAsync(
            Arg.Is<TrainerPublicProfile>(p => WaitsForReview(p, "Great session!")), Arg.Any<CancellationToken>());
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    // A comment never goes on the coach's public page before the gym has read it.
    private static bool WaitsForReview(TrainerPublicProfile profile, string comment) =>
        profile.Testimonials.Single() is { IsApproved: false } testimonial && testimonial.CommentText == comment;

    private void RatingsAreOnFor(SubmitTrainerRatingCommand command) =>
        _gymPlanService.IsFeatureEnabledAsync(command.GymId, "trainer_ratings", Arg.Any<CancellationToken>()).Returns(true);

    [Fact]
    public async Task Handle_CoachWithAProfile_NewCommentWaitsForReview()
    {
        var command = CreateValidCommand();
        RatingsAreOnFor(command);
        var profile = TrainerPublicProfile.Create(command.TrainerId, command.GymId).Value;
        _profileRepository.GetByTrainerAndGymAsync(command.TrainerId, command.GymId, Arg.Any<CancellationToken>()).Returns(profile);

        await _sut.Handle(command, CancellationToken.None);

        WaitsForReview(profile, "Great session!").Should().BeTrue();
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Theory]
    [InlineData(null)]
    [InlineData("  ")]
    public async Task Handle_StarsWithoutWords_CountInTheAverageAndMakeNoTestimonial(string? comment)
    {
        var command = CreateValidCommand() with { Comment = comment, Stars = 5 };
        RatingsAreOnFor(command);
        _ratingRepository.GetStarTotalsAsync(command.TrainerId, command.GymId, Arg.Any<CancellationToken>()).Returns(new StarTotals(2, 8));

        (await _sut.Handle(command, CancellationToken.None)).IsSuccess.Should().BeTrue();

        await _profileRepository.Received(1).AddAsync(
            Arg.Is<TrainerPublicProfile>(p => p.DisplayRating == 4.33m && p.Testimonials.Count == 0), Arg.Any<CancellationToken>());
        _events.Received(1).Enqueue(new TrainerRatedIntegrationEvent(command.TrainerId, command.GymId, 5));
    }

    [Fact]
    public async Task Handle_SomeoneWhoNeverTrainedWithTheCoach_CannotRateThem()
    {
        var command = CreateValidCommand();
        RatingsAreOnFor(command);
        _assignments.IsClientOfTrainerAsync(command.TrainerId, command.GymId, command.ClientId, Arg.Any<CancellationToken>()).Returns(false);

        (await _sut.Handle(command, CancellationToken.None)).Error.Should().Be(GamificationErrors.NotClientOfTrainer);

        await _unitOfWork.DidNotReceiveWithAnyArgs().SaveChangesAsync(default);
    }

    [Theory]
    [InlineData(0)]
    [InlineData(6)]
    public async Task Handle_StarsOutOfRange_SavesNothing(int stars)
    {
        var command = CreateValidCommand() with { Stars = stars };
        RatingsAreOnFor(command);

        (await _sut.Handle(command, CancellationToken.None)).Error.Should().Be(GamificationErrors.InvalidStarRating);

        await _unitOfWork.DidNotReceiveWithAnyArgs().SaveChangesAsync(default);
    }

    [Fact]
    public async Task Handle_FeatureDisabled_ReturnsFeatureNotAvailable()
    {
        // Arrange
        var command = CreateValidCommand();
        _gymPlanService.IsFeatureEnabledAsync(command.GymId, "trainer_ratings", Arg.Any<CancellationToken>())
            .Returns(false);
        _gymPlanService.GetPlanCodeAsync(command.GymId, Arg.Any<CancellationToken>())
            .Returns("free");

        // Act
        var result = await _sut.Handle(command, CancellationToken.None);

        // Assert
        result.IsFailure.Should().BeTrue();
        result.Error.Code.Should().Be("PLAN.FEATURE_NOT_AVAILABLE");
        await _ratingRepository.DidNotReceive().AddAsync(Arg.Any<TrainerRating>(), Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Handle_AlreadyRatedForSession_ReturnsFailure()
    {
        // Arrange
        var command = CreateValidCommand();
        _gymPlanService.IsFeatureEnabledAsync(command.GymId, "trainer_ratings", Arg.Any<CancellationToken>())
            .Returns(true);
        _gymPlanService.GetPlanCodeAsync(command.GymId, Arg.Any<CancellationToken>())
            .Returns("pro");

        var existingRatingResult = TrainerRating.Create(new TrainerRatingDetails
        {
            GymId = command.GymId,
            TrainerId = command.TrainerId,
            ClientId = command.ClientId,
            SessionId = command.SessionId,
            Stars = 4,
            Comment = "Good"
        });
        _ratingRepository.GetBySessionAsync(command.SessionId, Arg.Any<CancellationToken>())
            .Returns(existingRatingResult.Value);

        // Act
        var result = await _sut.Handle(command, CancellationToken.None);

        // Assert
        result.IsFailure.Should().BeTrue();
        result.Error.Code.Should().Be(GamificationErrors.AlreadyRatedForSession.Code);
        await _ratingRepository.DidNotReceiveWithAnyArgs().AddAsync(default!, default);
        await _unitOfWork.DidNotReceiveWithAnyArgs().SaveChangesAsync(default);
    }
}
