namespace GymApp.Modules.Billing.Application.Abstractions;

/// <summary>The cached plan limits and legacy features of a gym (IGymPlanService). Remove the key when they change.</summary>
public static class GymPlanCache
{
    /// <summary>The "v2" lets a new version of the cached shape start fresh for all gyms.</summary>
    public static string KeyFor(Guid gymId) => $"v2:plan-features:{gymId}";
}
