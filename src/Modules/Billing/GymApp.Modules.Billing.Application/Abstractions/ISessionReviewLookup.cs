namespace GymApp.Modules.Billing.Application.Abstractions;

/// <summary>Whether the member's objection to any of these sessions still waits for the desk's answer.</summary>
public interface ISessionReviewLookup
{
    Task<bool> AnyWaitingAsync(IReadOnlyCollection<Guid> sessionIds, CancellationToken cancellationToken = default);
}
