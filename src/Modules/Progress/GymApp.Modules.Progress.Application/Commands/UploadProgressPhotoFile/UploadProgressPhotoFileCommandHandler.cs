using GymApp.Common.Application.Abstractions;
using GymApp.Common.Application.Media;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Progress.Application.Abstractions;
using GymApp.Modules.Progress.Application.Commands.Shared;
using GymApp.Modules.Progress.Application.Commands.UploadProgressPhoto;
using GymApp.Modules.Progress.Application.DTOs;
using GymApp.Modules.Progress.Application.Mappers;
using GymApp.Modules.Progress.Domain;
using GymApp.Modules.Progress.Domain.Entities;
using GymApp.Modules.Progress.Domain.Enums;
using GymApp.Modules.Progress.Domain.Repositories;
using GymApp.Modules.Progress.Domain.ValueObjects;

namespace GymApp.Modules.Progress.Application.Commands.UploadProgressPhotoFile;

internal sealed class UploadProgressPhotoFileCommandHandler : ICommandHandler<UploadProgressPhotoFileCommand, ProgressPhotoDto>
{
    public const string Category = "progress-photos";

    private readonly IProgressPhotoRepository _photos;
    private readonly IProgressUnitOfWork _unitOfWork;
    private readonly IGymPlanService _planService;
    private readonly IMediaStorage _media;
    private readonly IDateTimeProvider _clock;

    public UploadProgressPhotoFileCommandHandler(
        IProgressPhotoRepository photos,
        IProgressUnitOfWork unitOfWork,
        IGymPlanService planService,
        IMediaStorage media,
        IDateTimeProvider clock)
    {
        _photos = photos;
        _unitOfWork = unitOfWork;
        _planService = planService;
        _media = media;
        _clock = clock;
    }

    public async Task<Result<ProgressPhotoDto>> Handle(UploadProgressPhotoFileCommand request, CancellationToken cancellationToken)
    {
        var denied = await PhotoUploadGate.CheckAsync(_planService, _photos, (request.UserId, request.GymId), cancellationToken);
        if (denied != Error.None)
            return Result.Failure<ProgressPhotoDto>(denied);

        var angle = string.IsNullOrEmpty(request.Angle) ? PhotoAngle.Front : ProgressNames.Read<PhotoAngle>(request.Angle);
        if (angle is null)
            return Result.Failure<ProgressPhotoDto>(ProgressErrors.InvalidPhotoAngle);

        var stored = await _media.SaveAsync(new MediaUpload(request.GymId, Category, request.Content), cancellationToken);
        if (stored.IsFailure)
            return Result.Failure<ProgressPhotoDto>(stored.Error);

        var photo = ProgressPhoto.Create(request.UserId, request.GymId, new ProgressPhotoDetails
        {
            PhotoUrl = stored.Value.Key,
            ThumbnailUrl = stored.Value.Key,
            Angle = angle.Value,
            Date = LatestIfAhead(request.Date),
            Notes = request.Notes,
        }).Value;
        photo.AttachFile(stored.Value.Key);

        try
        {
            await _photos.AddAsync(photo, cancellationToken);
            await _unitOfWork.SaveChangesAsync(cancellationToken);
        }
        catch
        {
            await _media.DeleteAsync(stored.Value.Key, cancellationToken);
            throw;
        }

        return Result.Success(ProgressMapper.ToDto(photo));
    }

    /// <summary>A phone with a wrong clock can date a photo ahead; no photo is from tomorrow.</summary>
    private DateOnly LatestIfAhead(DateOnly date)
    {
        var latest = ProgressPhoto.LatestDay(_clock.UtcNow);
        return date > latest ? latest : date;
    }
}
