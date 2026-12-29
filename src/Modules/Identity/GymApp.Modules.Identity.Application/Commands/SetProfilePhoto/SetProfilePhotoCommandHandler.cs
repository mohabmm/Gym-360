using GymApp.Common.Application.Media;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Identity.Application.Abstractions;
using GymApp.Modules.Identity.Application.Services;
using GymApp.Modules.Identity.Domain.Errors;
using GymApp.Modules.Identity.Domain.Repositories;
using GymApp.Modules.Identity.Domain.ValueObjects;

namespace GymApp.Modules.Identity.Application.Commands.SetProfilePhoto;

internal sealed class SetProfilePhotoCommandHandler : ICommandHandler<SetProfilePhotoCommand, string>
{
    private readonly IUserRepository _users;
    private readonly IMediaStorage _media;
    private readonly IIdentityUnitOfWork _unitOfWork;

    public SetProfilePhotoCommandHandler(IUserRepository users, IMediaStorage media, IIdentityUnitOfWork unitOfWork)
    {
        _users = users;
        _media = media;
        _unitOfWork = unitOfWork;
    }

    public async Task<Result<string>> Handle(SetProfilePhotoCommand request, CancellationToken cancellationToken)
    {
        var user = await _users.GetByIdAsync(request.UserId, cancellationToken);
        if (user is null)
            return Result.Failure<string>(UserErrors.NotFound(request.UserId));

        var stored = await _media.SaveAsync(new MediaUpload(request.GymId, ProfilePhotos.Category, request.Content), cancellationToken);
        if (stored.IsFailure)
            return Result.Failure<string>(stored.Error);

        var before = await _users.OwnPhotoKeyAsync(user, cancellationToken);
        var address = ProfilePhotos.AddressOf(stored.Value);
        user.UpdateProfile(new UserProfile(user.FirstName, user.LastName, address, user.DateOfBirth, user.Language));
        await _unitOfWork.SaveChangesAsync(cancellationToken);

        if (before is not null)
            await _media.DeleteAsync(before, cancellationToken);
        return Result.Success(address);
    }
}
