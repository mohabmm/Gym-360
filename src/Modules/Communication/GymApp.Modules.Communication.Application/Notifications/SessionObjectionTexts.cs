using GymApp.Modules.Communication.Domain.ValueObjects;

namespace GymApp.Modules.Communication.Application.Notifications;

/// <summary>
/// The member said "not me" about a recorded session: the objection, and how it ended for everyone it
/// concerns. Arabic first with the English counterpart.
/// </summary>
internal static class SessionObjectionTexts
{
    /// <summary>The coach has no review list and cannot settle it: the desk does.</summary>
    public static NotificationText SessionDisputedForCoach(string memberName) => new(
        "اعتراض على حصة",
        $"اعتراض من {memberName} على حصة اتسجّلت معاك. الاستقبال هيراجعها.",
        "Session disputed",
        $"{memberName} says a session you logged did not happen. The front desk will check it.");

    public static NotificationText SessionDisputeTakenBack(string memberName) => new(
        "الاعتراض اتسحب",
        $"الحصة اللي كان عليها اعتراض من {memberName} اتأكدت. مفيش مراجعة مطلوبة.",
        "Objection taken back",
        $"{memberName} confirmed the session after all. There is nothing to review.");

    /// <summary>The answer to the member's objection: without it they never knew what became of it.</summary>
    public static NotificationText SessionReversedForMember() => new(
        "الحصة اتلغت",
        "الحصة اللي قلت إنك ماحضرتهاش اترجّعت، ومش محسوبة من باقتك.",
        "Session taken back",
        "The session you said you did not attend was taken back and does not count in your package.");

    /// <summary>The desk asked and the session did happen. Said kindly: the member may simply have forgotten it.</summary>
    public static NotificationText SessionKeptForMember() => new(
        "راجعنا الحصة اللي سألت عنها",
        "الاستقبال راجع الحصة واتأكد إنها تمت، فهي محسوبة من باقتك. معادها وتفاصيلها هنا، ولو لسه عندك سؤال الاستقبال موجود.",
        "We checked the session you asked about",
        "Reception checked and the session did take place, so it stays counted in your package. Tap to see when it was. If something still looks wrong, please talk to reception.");

    /// <summary>The coach heard of the objection, so he hears how it ended. No word on who was right.</summary>
    public static NotificationText SessionKeptForCoach(string memberName) => new(
        "الحصة متأكدة",
        $"الاستقبال راجع حصتك مع {memberName} اللي كان عليها اعتراض، واتأكد إنها تمت. الحصة محسوبة.",
        "Session confirmed",
        $"Reception checked your session with {memberName} that was objected to: it took place, and it counts.");

    public static NotificationText SessionReversedForCoach(string memberName) => new(
        "حصة اتلغت بعد اعتراض",
        $"الاستقبال راجع اعتراض {memberName} وألغى الحصة، فهي مش محسوبة.",
        "Session taken back",
        $"Reception checked the objection of {memberName} and took the session back: it does not count.");

    public static NotificationText SessionDisputed(string memberName) => new(
        "اعتراض على حصة",
        $"اعتراض من {memberName} على حصة متسجّلة. مكانها قايمة المراجعة.",
        "Session disputed",
        $"{memberName} says a logged session did not happen. Review it in the review list.");
}
