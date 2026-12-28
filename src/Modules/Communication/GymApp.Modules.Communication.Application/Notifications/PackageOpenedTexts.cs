using System.Globalization;
using GymApp.Modules.Communication.Domain.ValueObjects;

namespace GymApp.Modules.Communication.Application.Notifications;

/// <summary>The desk opened a package (trial or paid): what the member and their coach read.</summary>
internal static class PackageOpenedTexts
{
    public static NotificationText ForMember(string coachName, bool isTrial, int sessions) => new(
        isTrial ? "حصصك التجريبية جاهزة ✅" : "باقتك اشتغلت ✅",
        $"{ArabicCount.Sessions(sessions)} مع كابتن {coachName}.",
        isTrial ? "Your free sessions are ready ✅" : "Your package is open ✅",
        $"{English(sessions)} with Coach {coachName}.");

    public static NotificationText ForCoach(string memberName, OpenedPackage package)
    {
        var (kindAr, kindEn) = package.IsTrial ? (" تجريبية", " free trial") : (string.Empty, string.Empty);
        var (planAr, planEn) = package.WithStarterPlan ? (" أول خطوة: خطة 3 أيام.", " First step: a 3-day plan.") : (string.Empty, string.Empty);
        return new(
            package.IsAlreadyTheirClient ? $"باقة جديدة معاك: {memberName}" : $"عميل جديد معاك: {memberName} 💪",
            $"{ArabicCount.Sessions(package.Sessions)}{kindAr}.{planAr}",
            package.IsAlreadyTheirClient ? $"A new package with you: {memberName}" : $"New client for you: {memberName} 💪",
            $"{English(package.Sessions)}{kindEn}.{planEn}");
    }

    private static string English(int sessions) =>
        sessions == 1 ? "1 session" : $"{sessions.ToString(CultureInfo.InvariantCulture)} sessions";
}

internal sealed record OpenedPackage(bool IsTrial, int Sessions, bool IsAlreadyTheirClient, bool WithStarterPlan);
