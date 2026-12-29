using GymApp.Modules.Communication.Domain.ValueObjects;
using GymApp.Modules.Scheduling.IntegrationEvents;

namespace GymApp.Modules.Communication.Application.Notifications;

/// <summary>
/// What the member and the coach read about a recorded session: it is there, it waits for a yes, it was
/// taken back. Arabic first with the English counterpart.
/// </summary>
internal static class SessionNoticeTexts
{
    public static NotificationText SessionRecapReady(string coachName) => new(
        "ملخص حصتك جاهز 💪",
        $"حصتك مع كابتن {coachName} اتسجّلت: رفعت كام، وإيه اللي اتحسن.",
        "Your session recap is ready 💪",
        $"Coach {coachName} logged your session. See what you lifted and what went up.");

    public static NotificationText SessionConfirmRequest(string coachName) => new(
        "أكّد حصتك",
        $"حصة مع كابتن {coachName} اتسجّلت لك. محتاجة تأكيدك إنها حصلت.",
        "Confirm your session",
        $"Coach {coachName} logged a session for you. Tap to confirm it took place.");

    /// <summary>
    /// A session recorded by mistake: said to the member with its day and who corrected it. "Does not count" and
    /// not "is back": the rest of its package may have been cancelled, and then nothing goes back to it.
    /// </summary>
    public static NotificationText SessionTakenBackForMember(string coachName, SessionTakenBack back)
    {
        var (byAr, byEn) = back.ByCoach ? ($"كابتن {coachName}", $"Coach {coachName}") : ("الاستقبال", "the front desk");
        return new(
            "حصة اترجّعت",
            $"حصة {DayText.Arabic(back.Day)} مع كابتن {coachName} اترجّعت، ومش محسوبة من باقتك. التعديل من {byAr}.",
            "A session was taken back",
            $"Your session on {DayText.English(back.Day)} with Coach {coachName} was taken back by {byEn} and does not count in your package.");
    }

    /// <summary>The desk took back a session the coach recorded.</summary>
    public static NotificationText SessionTakenBackForCoach(string memberName, SessionTakenBack back)
    {
        var hasReason = !string.IsNullOrWhiteSpace(back.Reason);
        return new(
            "حصة اترجّعت",
            $"الاستقبال رجّع حصة {memberName} يوم {DayText.Arabic(back.Day)}، فهي مش محسوبة.{(hasReason ? $" السبب: {back.Reason}" : "")}",
            "Session taken back",
            $"Reception took back {memberName}'s session on {DayText.English(back.Day)}: it does not count.{(hasReason ? $" Reason: {back.Reason}" : "")}");
    }
}
