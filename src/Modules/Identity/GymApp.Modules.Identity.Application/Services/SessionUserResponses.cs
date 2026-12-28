using GymApp.Common.Application.Tenancy;
using GymApp.Modules.Identity.Application.DTOs;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;

namespace GymApp.Modules.Identity.Application.Services;

/// <summary>
/// The user sent back with a renewed session: an owner in the gym they chose, everybody else in
/// their own gym.
/// </summary>
internal sealed class SessionUserResponses
{
    private readonly IGymRegistry _gymRegistry;
    private readonly FirstPasswordPolicy _firstPassword;

    public SessionUserResponses(IGymRegistry gymRegistry, FirstPasswordPolicy firstPassword)
    {
        _gymRegistry = gymRegistry;
        _firstPassword = firstPassword;
    }

    /// <summary>The gym this session was on, while the owner still owns it.</summary>
    public async Task<GymRegistration?> ChosenGymAsync(User user, Guid? gymId, CancellationToken cancellationToken) =>
        gymId is { } chosen ? await OwnerGymScope.FindOwnedGymAsync(_gymRegistry, user, chosen, cancellationToken) : null;

    public Task<GymRegistration?> FindGymAsync(Guid gymId, CancellationToken cancellationToken) =>
        _gymRegistry.FindAsync(gymId, cancellationToken);

    /// <summary>With <paramref name="chosenGym"/>, an owner's session on that gym.</summary>
    public Task<UserResponse> InGymAsync(User user, GymRegistration? chosenGym, CancellationToken cancellationToken) =>
        _firstPassword.TellAsync(chosenGym is null ? Member(user) : Owner(user, chosenGym), user, cancellationToken);

    private static UserResponse Owner(User user, GymRegistration gym) =>
        new(
            user.Id,
            user.Email.Value,
            user.FirstName,
            user.LastName,
            user.Role.ToRoleClaim(),
            gym.GymId,
            gym.Name,
            PrincipalType: "Owner",
            OwnerId: user.OwnerId);

    private static UserResponse Member(User user) =>
        new(
            user.Id,
            user.Email.Value,
            user.FirstName,
            user.LastName,
            user.Role.ToRoleClaim(),
            user.GymMemberships.FirstOrDefault(m => m.IsActive)?.GymId,
            null);
}
