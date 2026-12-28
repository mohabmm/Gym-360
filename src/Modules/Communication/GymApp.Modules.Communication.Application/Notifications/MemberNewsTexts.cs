using GymApp.Modules.Communication.Domain.ValueObjects;

namespace GymApp.Modules.Communication.Application.Notifications;

/// <summary>What a member did or said that their coach should know. It reads the same for a man and a woman.</summary>
internal static class MemberNewsTexts
{
    /// <summary>The words themselves stay on the session: a phone's lock screen is seen by others.</summary>
    public static NotificationText NoteAfterSession(string memberName) => new(
        $"ملاحظة من {memberName} بعد الحصة",
        "مكتوبة على الحصة في صفحة العميل.",
        $"A note from {memberName} after the session",
        "It is written on the session, on the client's page.");

    public static NotificationText GoalChanged(string memberName) => new(
        $"هدف {memberName} اتغيّر",
        "الهدف والمعاد الجديد في صفحة العميل، ومحتاجين تقديرك.",
        $"{memberName} has a new goal",
        "The new goal and date are on the client's page and need your estimate.");
}
