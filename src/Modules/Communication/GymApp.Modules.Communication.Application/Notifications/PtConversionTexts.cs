using System.Globalization;
using GymApp.Modules.Communication.Domain.ValueObjects;

namespace GymApp.Modules.Communication.Application.Notifications;

/// <summary>
/// Wording of the trial-to-paid notifications (pt.trial_recap, pt.package_interest,
/// pt.trial_followups), Arabic first with the English counterpart.
/// </summary>
internal static class PtConversionTexts
{
    private static readonly CultureInfo Inv = CultureInfo.InvariantCulture;

    public static NotificationText RecapForMember(string coachName) => new(
        "خطتك من المدرب جاهزة",
        $"خطة تدريبك من كابتن {coachName} بعد الحصص التجريبية وصلت، ومعاها باقات الجيم.",
        "Your coach's plan is ready",
        $"Coach {coachName} sent you your training plan after the trial. Tap to see it.");

    public static NotificationText InterestForStaff(string memberName, int? sessions, string? packageName = null)
    {
        var (ar, en) = Wanted(sessions, packageName);
        return new(
            $"طلب باقة من {memberName}",
            $"المطلوب: {ar}. باقي مكالمة لإتمام الاشتراك.",
            $"{memberName} wants a package",
            $"Asked for: {en}. A call is needed to close it.");
    }

    /// <summary>The package as the gym named it, with its sessions only when the name does not say them.</summary>
    private static (string Ar, string En) Wanted(int? sessions, string? packageName)
    {
        if (sessions is not { } n)
            return ("باقة تدريب شخصي", "a PT package");

        var (countAr, countEn) = (ArabicCount.Sessions(n), $"{n.ToString(Inv)} sessions");
        if (string.IsNullOrWhiteSpace(packageName))
            return ($"باقة {countAr}", countEn);

        return packageName.Contains(n.ToString(Inv), StringComparison.Ordinal)
            ? ($"«{packageName}»", $"\"{packageName}\"")
            : ($"«{packageName}» ({countAr})", $"\"{packageName}\" ({countEn})");
    }

    public static NotificationText TrialFinishedForMember(string coachName) => new(
        "خلصت حصصك التجريبية 🎉",
        $"نتيجتك مع كابتن {coachName} وباقات الجيم وأسعارها هنا.",
        "Your free sessions are done 🎉",
        $"What you did with Coach {coachName}, and the gym's packages and prices, are here.");

    public static NotificationText FollowUpDay3ForMember(string coachName) => new(
        "نكمّل؟",
        $"فات 3 أيام على آخر حصة مع كابتن {coachName}. باقات الجيم وأسعارها هنا.",
        "Shall we go on?",
        $"It's been 3 days since your last session with Coach {coachName}. The gym's packages and prices are here.");

    /// <summary>Nobody holds a place or waits: it says only what is there.</summary>
    public static NotificationText LastChanceForMember(string coachName) => new(
        "آخر تذكير مننا",
        $"ولو فيه نية نكمّل مع كابتن {coachName}، باقات الجيم وأسعارها هنا في أي وقت.",
        "Our last reminder",
        $"If you want to go on with Coach {coachName}, the gym's packages and prices are here any time.");
}
