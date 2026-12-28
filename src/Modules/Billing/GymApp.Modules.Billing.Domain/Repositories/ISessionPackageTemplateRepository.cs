using GymApp.Modules.Billing.Domain.Entities;

namespace GymApp.Modules.Billing.Domain.Repositories;

public interface ISessionPackageTemplateRepository
{
    Task<SessionPackageTemplate?> GetByIdAsync(Guid id, CancellationToken cancellationToken = default);
    /// <summary>The gym's packages, fewest sessions first; hidden (inactive) ones only when asked.</summary>
    Task<IReadOnlyList<SessionPackageTemplate>> GetByGymIdAsync(Guid gymId, bool includeInactive = false, CancellationToken cancellationToken = default);
    Task AddAsync(SessionPackageTemplate template, CancellationToken cancellationToken = default);
    void Update(SessionPackageTemplate template);
    void Remove(SessionPackageTemplate template);
}
