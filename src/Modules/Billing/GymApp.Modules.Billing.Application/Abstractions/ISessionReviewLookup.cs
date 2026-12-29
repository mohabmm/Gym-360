using GymApp.Modules.Billing.Domain.ValueObjects;

namespace GymApp.Modules.Billing.Application.Abstractions;

/// <summary>What is still open about a package's sessions, before what is left of it is cancelled.</summary>
public interface ISessionReviewLookup
{
    /// <summary>Whether the member's objection to any of these sessions still waits for the desk's answer.</summary>
    Task<bool> AnyWaitingAsync(IReadOnlyCollection<Guid> sessionIds, CancellationToken cancellationToken = default);

    /// <summary>The sessions the coach recorded a moment ago that no package has counted yet.</summary>
    Task<IReadOnlyList<Guid>> JustRecordedAsync(PackageParticipants pair, CancellationToken cancellationToken = default);
}
