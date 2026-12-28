using GymApp.Modules.Identity.Application.Abstractions;
using GymApp.Modules.Identity.Application.Common;
using GymApp.Modules.Identity.Application.DTOs;
using GymApp.Modules.Identity.Domain.Entities;

namespace GymApp.Modules.Identity.Application.Services;

/// <summary>
/// What the super admin's switches mean right now. Read from the database each time, so a change
/// works at once.
/// </summary>
internal sealed class FirstPasswordPolicy
{
    private readonly IPlatformSettingsRepository _settings;

    public FirstPasswordPolicy(IPlatformSettingsRepository settings)
    {
        _settings = settings;
    }

    /// <summary>The first password of the next person added.</summary>
    public async Task<string> NextAsync(CancellationToken cancellationToken) =>
        (await ReadAsync(cancellationToken)).OwnForEach ? FirstPassword.New() : StaffCreatedAccount.DefaultPassword;

    /// <summary>Tells the app at sign-in whether this person has to choose a new password, and may skip it for now.</summary>
    public async Task<UserResponse> TellAsync(UserResponse response, User user, CancellationToken cancellationToken) =>
        response with { OnFirstPassword = user.OnFirstPassword, CanSkipNewPassword = await CanSkipAsync(user, cancellationToken) };

    /// <summary>The same in the profile, which the apps read each time they open.</summary>
    public async Task<UserProfileResponse> TellAsync(UserProfileResponse response, User user, CancellationToken cancellationToken) =>
        response with { OnFirstPassword = user.OnFirstPassword, CanSkipNewPassword = await CanSkipAsync(user, cancellationToken) };

    private async Task<bool> CanSkipAsync(User user, CancellationToken cancellationToken) =>
        user.OnFirstPassword && (await ReadAsync(cancellationToken)).CanSkip;

    private async Task<FirstPasswordSettings> ReadAsync(CancellationToken cancellationToken) =>
        FirstPasswordSettings.From(await _settings.GetAllAsync(cancellationToken));
}
