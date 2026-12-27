using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Modules.Gyms.Domain.Enums;
using GymApp.Modules.Gyms.Domain.Errors;
using GymApp.Modules.Gyms.Domain.Repositories;
using GymApp.Modules.Gyms.Domain.ValueObjects;
using GymApp.Modules.Gyms.Application.Abstractions;
using GymApp.Modules.Gyms.Application.IntegrationEvents;

namespace GymApp.Modules.Gyms.Application.Commands.CreateAnnouncement;

internal sealed class CreateAnnouncementCommandHandler : ICommandHandler<CreateAnnouncementCommand, Guid>
{
    private readonly IGymRepository _gymRepository;
    private readonly IAnnouncementRepository _announcementRepository;
    private readonly IGymsUnitOfWork _unitOfWork;
    private readonly IIntegrationEventPublisher _integrationEvents;

    public CreateAnnouncementCommandHandler(
        IGymRepository gymRepository,
        IAnnouncementRepository announcementRepository,
        IGymsUnitOfWork unitOfWork,
        IIntegrationEventPublisher integrationEvents)
    {
        _gymRepository = gymRepository;
        _announcementRepository = announcementRepository;
        _unitOfWork = unitOfWork;
        _integrationEvents = integrationEvents;
    }

    public async Task<Result<Guid>> Handle(CreateAnnouncementCommand request, CancellationToken cancellationToken)
    {
        var gym = await _gymRepository.GetByIdAsync(request.GymId, cancellationToken);
        if (gym is null)
            return Result.Failure<Guid>(GymErrors.NotFound);

        if (!Enum.TryParse<AnnouncementCategory>(request.Category, ignoreCase: true, out var category) || !Enum.IsDefined(category))
            category = AnnouncementCategory.General;

        if (!Enum.TryParse<TargetAudience>(request.TargetAudience, ignoreCase: true, out var audience) || !Enum.IsDefined(audience))
            audience = TargetAudience.All;

        var announcement = Announcement.Create(
            request.GymId,
            new AnnouncementDetails
            {
                Title = request.Title,
                Content = request.Content,
                ImageUrl = request.ImageUrl,
                Category = category,
                TargetAudience = audience
            },
            request.ScheduledAt,
            request.CreatedBy);

        // A draft waits for the staff to publish it, and a scheduled one for its time.
        if (request.ScheduledAt is null && !request.IsDraft)
            announcement.Publish();

        AnnouncementPublisher.EnqueueIfFirstOut(_integrationEvents, announcement);

        await _announcementRepository.AddAsync(announcement, cancellationToken);
        await _unitOfWork.SaveChangesAsync(cancellationToken);

        return Result.Success(announcement.Id);
    }
}
