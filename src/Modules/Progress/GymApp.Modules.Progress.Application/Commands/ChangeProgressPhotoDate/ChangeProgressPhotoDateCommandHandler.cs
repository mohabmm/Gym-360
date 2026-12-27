using GymApp.Common.Application.Abstractions;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Progress.Application.Abstractions;
using GymApp.Modules.Progress.Application.DTOs;
using GymApp.Modules.Progress.Application.Mappers;
using GymApp.Modules.Progress.Domain;
using GymApp.Modules.Progress.Domain.Repositories;

namespace GymApp.Modules.Progress.Application.Commands.ChangeProgressPhotoDate;

/// <summary>A story already sent keeps the weeks and weight it was sent with; the next one uses the new day.</summary>
internal sealed class ChangeProgressPhotoDateCommandHandler : ICommandHandler<ChangeProgressPhotoDateCommand, ProgressPhotoDto>
{
    /// <summary>The furthest a phone's clock can be ahead of UTC.</summary>
    private const int HoursAhead = 14;

    private readonly IProgressPhotoRepository _photos;
    private readonly IProgressUnitOfWork _unitOfWork;
    private readonly IDateTimeProvider _clock;

    public ChangeProgressPhotoDateCommandHandler(IProgressPhotoRepository photos, IProgressUnitOfWork unitOfWork, IDateTimeProvider clock)
    {
        _photos = photos;
        _unitOfWork = unitOfWork;
        _clock = clock;
    }

    public async Task<Result<ProgressPhotoDto>> Handle(ChangeProgressPhotoDateCommand request, CancellationToken cancellationToken)
    {
        if (request.Date > DateOnly.FromDateTime(_clock.UtcNow.AddHours(HoursAhead)))
            return Result.Failure<ProgressPhotoDto>(ProgressErrors.PhotoDateInFuture);

        var photo = await _photos.GetByIdAsync(request.PhotoId, cancellationToken);
        if (photo is null || photo.UserId != request.UserId)
            return Result.Failure<ProgressPhotoDto>(ProgressErrors.PhotoNotFound);

        photo.TakenOn(request.Date);
        await _unitOfWork.SaveChangesAsync(cancellationToken);
        return Result.Success(ProgressMapper.ToDto(photo));
    }
}
