namespace GymApp.Modules.Billing.Shared;

/// <summary>How long a member has really been with the gym, for what is said of them to others.</summary>
public interface ITimeWithGymLookup
{
    Task<TimeWithGym> GetAsync(Guid gymId, Guid memberId, CancellationToken cancellationToken = default);
}

/// <param name="Since">The day they joined, or their first session when that was earlier. Null when the gym knows neither.</param>
/// <param name="Sessions">Sessions taken with a coach here; those taken back are not counted.</param>
public sealed record TimeWithGym(DateOnly? Since, int Sessions);
