using System.Globalization;
using GymApp.Modules.Billing.IntegrationEvents;
using GymApp.Modules.Communication.Domain.ValueObjects;

namespace GymApp.Modules.Communication.Application.Notifications;

/// <summary>
/// The desk cancelled what was left of a package. Both are told what changed and what stays, with no
/// word on whose mistake it was.
/// </summary>
internal static class PackageCancelledTexts
{
    public static NotificationText ForMember(string coachName, SessionsCancelled sessions)
    {
        var (backAr, backEn) = sessions.GivenBack > 0m
            ? ($" رجع لك {Money(sessions.GivenBack)} جنيه.", $" EGP {Money(sessions.GivenBack)} was given back to you.")
            : (string.Empty, string.Empty);
        return new(
            "الباقي من باقتك اتلغى",
            $"الاستقبال لغى {ArabicCount.Sessions(sessions.Cancelled)} من باقتك مع كابتن {coachName}.{TakenArabic(sessions)}{backAr}",
            "The rest of your package was cancelled",
            $"The front desk cancelled {English(sessions.Cancelled)} of your package with Coach {coachName}.{TakenEnglish(sessions)}{backEn}");
    }

    public static NotificationText ForCoach(string memberName, SessionsCancelled sessions) => new(
        $"الباقي من باقة {memberName} اتلغى",
        $"الاستقبال لغى {ArabicCount.Sessions(sessions.Cancelled)}.{TakenArabic(sessions)}",
        $"The rest of {memberName}'s package was cancelled",
        $"The front desk cancelled {English(sessions.Cancelled)}.{TakenEnglish(sessions)}");

    private static string TakenArabic(SessionsCancelled sessions) =>
        sessions.Taken == 0 ? string.Empty : $" الحصص اللي اتاخدت ({Digits(sessions.Taken)}) محسوبة زي ما هي.";

    private static string TakenEnglish(SessionsCancelled sessions) =>
        sessions.Taken == 0 ? string.Empty : $" The sessions already taken ({Digits(sessions.Taken)}) stay counted.";

    private static string English(int sessions) => sessions == 1 ? "1 session" : $"{Digits(sessions)} sessions";

    private static string Digits(int count) => count.ToString(CultureInfo.InvariantCulture);

    private static string Money(decimal amount) =>
        amount.ToString(decimal.IsInteger(amount) ? "#,##0" : "#,##0.00", CultureInfo.InvariantCulture);
}
