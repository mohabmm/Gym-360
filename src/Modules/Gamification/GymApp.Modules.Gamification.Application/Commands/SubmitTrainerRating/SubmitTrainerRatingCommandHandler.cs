using GymApp.Modules.Gamification.IntegrationEvents;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Gamification.Domain.Entities;
using GymApp.Modules.Gamification.Domain.Errors;
using GymApp.Modules.Gamification.Domain.Repositories;
using GymApp.Modules.Gamification.Application.Abstractions;
using GymApp.Modules.Gamification.Domain.ValueObjects;

namespace GymApp.Modules.Gamification.Application.Commands.SubmitTrainerRating;

internal sealed class SubmitTrainerRatingCommandHandler : ICommandHandler<SubmitTrainerRatingCommand, Guid>
{
    private readonly ITrainerRatingRepository _ratingRepository;
    private readonly ITrainerPublicProfileRepository _profileRepository;
    private readonly RatingGate _gate;
    private readonly IIntegrationEventPublisher _integrationEvents;
    private readonly IGamificationUnitOfWork _unitOfWork;

    public SubmitTrainerRatingCommandHandler(
        ITrainerRatingRepository ratingRepository,
        ITrainerPublicProfileRepository profileRepository,
        RatingGate gate,
        IIntegrationEventPublisher integrationEvents,
        IGamificationUnitOfWork unitOfWork)
    {
        _ratingRepository = ratingRepository;
        _profileRepository = profileRepository;
        _gate = gate;
        _integrationEvents = integrationEvents;
        _unitOfWork = unitOfWork;
    }

    public async Task<Result<Guid>> Handle(SubmitTrainerRatingCommand request, CancellationToken cancellationToken)
    {
        var refused = await _gate.CheckAsync(request, cancellationToken);
        if (refused != Error.None)
            return Result.Failure<Guid>(refused);

        if (await _ratingRepository.GetBySessionAsync(request.SessionId, cancellationToken) is not null)
            return Result.Failure<Guid>(GamificationErrors.AlreadyRatedForSession);

        var rating = TrainerRating.Create(new TrainerRatingDetails
        {
            GymId = request.GymId,
            TrainerId = request.TrainerId,
            ClientId = request.ClientId,
            SessionId = request.SessionId,
            Stars = request.Stars,
            Comment = request.Comment
        });

        if (rating.IsFailure)
            return Result.Failure<Guid>(rating.Error);

        await _ratingRepository.AddAsync(rating.Value, cancellationToken);
        await UpdateCoachPageAsync(request, cancellationToken);
        _integrationEvents.Enqueue(new TrainerRatedIntegrationEvent(request.TrainerId, request.GymId, request.Stars));

        await _unitOfWork.SaveChangesAsync(cancellationToken);

        return Result.Success(rating.Value.Id);
    }

    private async Task UpdateCoachPageAsync(SubmitTrainerRatingCommand request, CancellationToken cancellationToken)
    {
        var earlier = await _ratingRepository.GetStarTotalsAsync(request.TrainerId, request.GymId, cancellationToken);
        var profile = await GetOrAddProfileAsync(request, cancellationToken);

        profile.UpdateDisplayRating(earlier.AverageWith(request.Stars));

        // A written comment waits as a pending testimonial, so gym staff can moderate it before
        // it appears on the trainer's public profile.
        if (!string.IsNullOrWhiteSpace(request.Comment))
            profile.AddTestimonial(request.Comment, approved: false);
    }

    private async Task<TrainerPublicProfile> GetOrAddProfileAsync(
        SubmitTrainerRatingCommand request, CancellationToken cancellationToken)
    {
        var existing = await _profileRepository.GetByTrainerAndGymAsync(
            request.TrainerId, request.GymId, cancellationToken);
        if (existing is not null)
            return existing;

        var created = TrainerPublicProfile.Create(request.TrainerId, request.GymId).Value;
        await _profileRepository.AddAsync(created, cancellationToken);
        return created;
    }
}
