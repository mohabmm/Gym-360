using GymApp.Modules.Billing.Domain.ValueObjects;
using GymApp.Modules.Billing.Domain.Entities;

namespace GymApp.Modules.Billing.Domain.Repositories;

public interface ISessionPackageRepository
{
    Task<SessionPackage?> GetByIdAsync(Guid id, CancellationToken cancellationToken = default);
    Task<IReadOnlyList<SessionPackage>> GetByGymAsync(Guid gymId, CancellationToken cancellationToken = default);
    Task<IReadOnlyList<SessionPackage>> GetByMemberAsync(Guid gymId, Guid memberId, CancellationToken cancellationToken = default);
    Task<IReadOnlyList<SessionPackage>> GetByTrainerAsync(Guid gymId, Guid trainerId, CancellationToken cancellationToken = default);
    Task<SessionPackage?> GetActiveByMemberAndTrainerAsync(PackageParticipants participants, CancellationToken cancellationToken = default);
    /// <summary>The package with this coach whose rest the desk cancelled last, at or after <paramref name="sinceUtc"/> (tracked).</summary>
    Task<SessionPackage?> GetCancelledSinceAsync(PackageParticipants participants, DateTime sinceUtc, CancellationToken cancellationToken = default);
    /// <summary>All of the gym's packages with their usage history, read-only (PT reporting).</summary>
    Task<IReadOnlyList<SessionPackage>> GetByGymWithUsageAsync(Guid gymId, CancellationToken cancellationToken = default);
    /// <summary>pt.trial_followups: trial packages whose last free session was used at or after <paramref name="finishedSinceUtc"/> (tracked).</summary>
    Task<IReadOnlyList<SessionPackage>> GetFinishedTrialsAsync(DateTime finishedSinceUtc, CancellationToken cancellationToken = default);
    Task<bool> HasTrialAsync(PackageOwner owner, CancellationToken cancellationToken = default);
    /// <summary>Whether the member has a package with sessions left that has not expired at <paramref name="nowUtc"/>.</summary>
    Task<bool> HasActivePackageAsync(PackageOwner owner, DateTime nowUtc, CancellationToken cancellationToken = default);
    /// <summary>Packages sold to this member with this coach at or after <paramref name="sinceUtc"/>, read-only, newest first.</summary>
    Task<IReadOnlyList<SessionPackage>> GetSoldSinceAsync(PackageParticipants participants, DateTime sinceUtc, CancellationToken cancellationToken = default);
    Task<SessionPackage?> FindByUsageSessionAsync(PackageSessionRef session, CancellationToken cancellationToken = default);
    Task AddAsync(SessionPackage package, CancellationToken cancellationToken = default);
    void Update(SessionPackage package);
}
