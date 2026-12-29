using System.Globalization;

namespace GymApp.Modules.Communication.Application.Notifications;

/// <summary>A day as people say it in a notification: «الأحد 28 ديسمبر», "Sunday, Dec 28".</summary>
internal static class DayText
{
    private static readonly string[] Days = ["الأحد", "الاثنين", "الثلاثاء", "الأربعاء", "الخميس", "الجمعة", "السبت"];

    private static readonly string[] Months =
        ["يناير", "فبراير", "مارس", "أبريل", "مايو", "يونيو", "يوليو", "أغسطس", "سبتمبر", "أكتوبر", "نوفمبر", "ديسمبر"];

    public static string Arabic(DateOnly day) =>
        $"{Days[(int)day.DayOfWeek]} {day.Day.ToString(CultureInfo.InvariantCulture)} {Months[day.Month - 1]}";

    public static string English(DateOnly day) => day.ToString("dddd, MMM d", CultureInfo.InvariantCulture);
}
