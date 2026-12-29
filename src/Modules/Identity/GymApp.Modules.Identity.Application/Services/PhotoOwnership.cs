using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Repositories;

namespace GymApp.Modules.Identity.Application.Services;

public static class PhotoOwnership
{
    /// <summary>
    /// The file of the person's picture, when it is theirs to delete. Before the profile form was checked,
    /// somebody could have put the address of another person's picture on their own profile.
    /// </summary>
    public static async Task<string?> OwnPhotoKeyAsync(
        this IUserRepository users, User person, CancellationToken cancellationToken) =>
        ProfilePhotos.KeyBehind(person.ProfilePhotoUrl) is { } key
        && !await users.IsPhotoOfAnotherAsync(person.ProfilePhotoUrl!, person.Id, cancellationToken)
            ? key
            : null;
}
