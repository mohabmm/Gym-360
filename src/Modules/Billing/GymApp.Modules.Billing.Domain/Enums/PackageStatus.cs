namespace GymApp.Modules.Billing.Domain.Enums;

public enum PackageStatus
{
    Active = 0,
    Exhausted = 1,
    Expired = 2,

    /// <summary>Sold by mistake: the desk cancelled what was left. The sessions taken stay counted.</summary>
    Cancelled = 3
}
