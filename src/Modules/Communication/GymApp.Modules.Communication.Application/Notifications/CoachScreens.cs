namespace GymApp.Modules.Communication.Application.Notifications;

/// <summary>The screens of the coach's app a notice opens when tapped.</summary>
internal static class CoachScreens
{
    /// <summary>The data of a notice that opens one client's page.</summary>
    public static Dictionary<string, string> OpeningClient(Guid gymId, Guid memberId, string type) => new()
    {
        ["type"] = type,
        ["gymId"] = gymId.ToString(),
        ["memberId"] = memberId.ToString(),
        ["route"] = $"/clients/{memberId}",
    };
}
