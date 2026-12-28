using System.Globalization;
using GymApp.Common.Application.Time;
using GymApp.Modules.Communication.Domain.ValueObjects;

namespace GymApp.Modules.Communication.Application.Notifications;

/// <summary>What people are told about their own account. Facts only: what was done, by whom and when.</summary>
internal static class AccountTexts
{
    public static NotificationText NewPasswordFromReception(DateTime givenAtUtc)
    {
        var at = GymCalendar.LocalTime(givenAtUtc);
        return new(
            "كلمة مرور جديدة",
            $"الاستقبال عمل لك كلمة مرور جديدة يوم {On(at, "d/M/yyyy")} الساعة {On(at, "h:mm")} {(at.Hour < 12 ? "ص" : "م")}. تقدر تغيّرها في أي وقت من الإعدادات.",
            "New password",
            $"Reception gave you a new password on {On(at, "MMM d, yyyy")} at {On(at, "h:mm tt")}. You can change it at any time in Settings.");
    }

    private static string On(DateTime at, string format) => at.ToString(format, CultureInfo.InvariantCulture);
}
