namespace GymApp.Modules.Identity.Application.Contracts;

/// <summary>
/// Asks a gym whether it removed a member. Like <see cref="ICoachGymStanding"/>, the answer lives
/// in the gym's own data (Gyms module) and is read at sign-in without a selected gym, so the
/// implementation (Infrastructure) points the lookup at that gym first. It answers "not removed"
/// whenever the gym's data cannot be read.
/// </summary>
public interface IMemberGymStanding
{
    Task<bool> IsRemovedFromGymAsync(Guid gymId, Guid memberId, CancellationToken cancellationToken = default);
}
