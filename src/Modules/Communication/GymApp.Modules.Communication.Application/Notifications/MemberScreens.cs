namespace GymApp.Modules.Communication.Application.Notifications;

/// <summary>
/// The screens of the member's app a notice opens when tapped, on the phone's notification and in
/// the list. The app opens nothing for a notice that names no screen in its "route".
/// </summary>
internal static class MemberScreens
{
    /// <summary>My sessions: the ones waiting for the member's "yes, I was there" are on top.</summary>
    public const string Sessions = "/schedule";

    /// <summary>One of my sessions: when it was, with whom, and what was trained.</summary>
    public static string Session(Guid sessionId) => $"{Sessions}/sessions/{sessionId}";

    /// <summary>My packages: what is left, how to renew, and the payments.</summary>
    public const string Packages = "/more/membership";

    /// <summary>After the free trial: the coach's plan, the gym's packages and "I'm interested".</summary>
    public const string AfterTrial = "/progress/trial-complete";

    public const string Announcements = "/more/announcements";

    public const string Progress = "/progress";

    /// <summary>The notice's data with the screen its tap opens.</summary>
    public static Dictionary<string, string> Opening(string screen, Dictionary<string, string> data) =>
        new(data) { ["route"] = screen };
}
