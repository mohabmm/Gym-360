using GymApp.Common.Application.Abstractions;
using GymApp.Common.Application.Media;
using GymApp.Modules.Identity.Application.Services;
using GymApp.Modules.Identity.Domain.Repositories;

namespace GymApp.Modules.Identity.Infrastructure.Services;

/// <summary>Deletes the file of the person's own picture; the account itself goes last (see UserDataPurger).</summary>
internal sealed class ProfilePhotoEraser : IUserDataEraser
{
    private readonly IUserRepository _users;
    private readonly IMediaStorage _media;

    public ProfilePhotoEraser(IUserRepository users, IMediaStorage media)
    {
        _users = users;
        _media = media;
    }

    public string ModuleName => "Identity";

    public async Task<int> EraseAsync(Guid userId, CancellationToken cancellationToken = default)
    {
        if (await _users.GetByIdAsync(userId, cancellationToken) is not { } person
            || await _users.OwnPhotoKeyAsync(person, cancellationToken) is not { } key)
            return 0;

        await _media.DeleteAsync(key, cancellationToken);
        return 1;
    }
}
