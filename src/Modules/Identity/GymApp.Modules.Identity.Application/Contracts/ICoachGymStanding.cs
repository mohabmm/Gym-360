namespace GymApp.Modules.Identity.Application.Contracts;

/// <summary>
/// Asks a gym whether it removed a coach. The answer lives in the gym's own data (Gyms module),
/// which at sign-in is read without a selected gym, so the implementation (Infrastructure)
/// points the lookup at that gym first.
/// </summary>
public interface ICoachGymStanding
{
    Task<bool> IsRemovedFromGymAsync(Guid gymId, Guid trainerId, CancellationToken cancellationToken = default);
}
