using GymApp.Modules.Communication.Domain.ValueObjects;

namespace GymApp.Modules.Communication.Application.Notifications;

/// <summary>What a member did or said that their coach should know. It reads the same for a man and a woman.</summary>
internal static class MemberNewsTexts
{
    /// <summary>The words themselves stay on the session: a phone's lock screen is seen by others.</summary>
    public static NotificationText NoteAfterSession(string memberName) => new(
        $"ملاحظة من {memberName} بعد الحصة",
        "دوس تقراها قبل الحصة الجاية.",
        $"A note from {memberName} after the session",
        "Tap to read it before the next session.");

    public static NotificationText GoalChanged(string memberName) => new(
        $"هدف {memberName} اتغيّر",
        "دوس تشوف الهدف والمعاد الجديد، وقول تقديرك عليهم.",
        $"{memberName} has a new goal",
        "Tap to see the new goal and date, and say what you expect by then.");
}
