using GymApp.Common.Application.Abstractions;
using GymApp.Common.Application.Media;
using GymApp.Modules.Identity.Application.Services;
using GymApp.Modules.Identity.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace GymApp.Modules.Identity.Infrastructure.Services;

/// <summary>Deletes the file of the person's own picture; the account itself goes last (see UserDataPurger).</summary>
internal sealed class ProfilePhotoEraser : IUserDataEraser
{
    private readonly IdentityDbContext _db;
    private readonly IMediaStorage _media;

    public ProfilePhotoEraser(IdentityDbContext db, IMediaStorage media)
    {
        _db = db;
        _media = media;
    }

    public string ModuleName => "Identity";

    public async Task<int> EraseAsync(Guid userId, CancellationToken cancellationToken = default)
    {
        var address = await _db.Users.Where(u => u.Id == userId).Select(u => u.ProfilePhotoUrl).FirstOrDefaultAsync(cancellationToken);
        if (ProfilePhotos.KeyBehind(address) is not { } key)
            return 0;

        await _media.DeleteAsync(key, cancellationToken);
        return 1;
    }
}
