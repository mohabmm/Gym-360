using GymApp.Modules.Communication.Domain.ValueObjects;

namespace GymApp.Modules.Communication.Application.Notifications;

/// <summary>pt.voice_session_log: the coach left the member a voice report about a session.</summary>
internal static class VoiceReportTexts
{
    public static NotificationText ForMember(string coachName) => new(
        $"رسالة صوتية من كابتن {coachName} 🎙",
        "تقرير حصتك بالصوت وصل، ومكانه صفحة الحصة.",
        $"A voice message from Coach {coachName} 🎙",
        "The voice report about your session is on the session's page.");
}
