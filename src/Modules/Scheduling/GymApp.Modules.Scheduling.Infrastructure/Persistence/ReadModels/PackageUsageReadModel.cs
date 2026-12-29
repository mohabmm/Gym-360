namespace GymApp.Modules.Scheduling.Infrastructure.Persistence.ReadModels;

/// <summary>
/// Lightweight read model for billing.package_usage: which sessions a package has counted.
/// </summary>
internal sealed class PackageUsageReadModel
{
    public Guid Id { get; set; }
    public Guid SessionPackageId { get; set; }
    public Guid SessionId { get; set; }
    public string UsageType { get; set; } = string.Empty;
}
