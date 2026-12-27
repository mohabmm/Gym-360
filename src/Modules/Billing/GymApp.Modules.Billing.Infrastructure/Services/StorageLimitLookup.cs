using GymApp.Modules.Billing.Domain.Entities;

namespace GymApp.Modules.Billing.Infrastructure.Services;

/// <summary>Resolves a plan's storage limits by resource type, falling back to the platform defaults.</summary>
internal sealed class StorageLimitLookup
{
    private readonly List<PlanStorageLimit> _limits;

    public StorageLimitLookup(List<PlanStorageLimit> limits) => _limits = limits;

    public int PhotoLimitPerMember => (int?)Find("progress_photos_per_member")?.LimitValue ?? 5;

    private PlanStorageLimit? Find(string resourceType) =>
        _limits.FirstOrDefault(sl => sl.ResourceType == resourceType);
}
