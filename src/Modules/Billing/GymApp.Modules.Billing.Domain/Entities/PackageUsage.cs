using GymApp.Common.Domain;
using GymApp.Modules.Billing.Domain.Enums;

namespace GymApp.Modules.Billing.Domain.Entities;

public sealed class PackageUsage : Entity
{
    private PackageUsage() { }

    public Guid SessionPackageId { get; private set; }
    public Guid SessionId { get; private set; }
    public DateTime UsedAt { get; private set; }
    public PackageUsageType UsageType { get; private set; }

    /// <summary>The coach it was with. Null on old rows: the coach the package was sold with.</summary>
    public Guid? TrainerId { get; private set; }

    internal static PackageUsage Create(
        SessionPackage package,
        Guid sessionId,
        PackageUsageType usageType)
    {
        return new PackageUsage
        {
            Id = Guid.NewGuid(),
            SessionPackageId = package.Id,
            SessionId = sessionId,
            UsedAt = DateTime.UtcNow,
            UsageType = usageType,
            TrainerId = package.TrainerId
        };
    }

    /// <summary>The session is given back to the member, and taken off the coach it was counted for.</summary>
    internal static PackageUsage Reversing(SessionPackage package, PackageUsage counted)
    {
        var reversal = Create(package, counted.SessionId, PackageUsageType.Reversed);
        reversal.TrainerId = package.CoachOf(counted);
        return reversal;
    }
}
