namespace GymApp.Modules.Billing.Shared;

/// <summary>Whether the gym and a member are done with each other.</summary>
public interface IOpenAccountLookup
{
    /// <summary>A package of theirs is still running, or they owe the gym money.</summary>
    Task<bool> HasSomethingOpenAsync(Guid gymId, Guid memberId, CancellationToken cancellationToken = default);
}
