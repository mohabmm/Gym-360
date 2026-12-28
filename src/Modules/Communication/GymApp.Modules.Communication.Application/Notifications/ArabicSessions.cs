using System.Globalization;

namespace GymApp.Modules.Communication.Application.Notifications;

/// <summary>A number of sessions as Arabic says it: حصة واحدة، حصتين، 8 حصص، 12 حصة.</summary>
internal static class ArabicSessions
{
    public static string Count(int sessions) => sessions switch
    {
        1 => "حصة واحدة",
        2 => "حصتين",
        _ => $"{sessions.ToString(CultureInfo.InvariantCulture)} {(sessions % 100 is >= 3 and <= 10 ? "حصص" : "حصة")}",
    };
}
