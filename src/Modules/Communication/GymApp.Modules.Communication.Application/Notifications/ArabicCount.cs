using System.Globalization;

namespace GymApp.Modules.Communication.Application.Notifications;

/// <summary>A number with the word it counts, in the form Arabic uses for that number.</summary>
internal static class ArabicCount
{
    public static string Days(int count) => $"{Digits(count)} {(IsFew(count) ? "أيام" : "يوم")}";

    public static string Sessions(int count) => count switch
    {
        1 => "حصة واحدة",
        2 => "حصتين",
        _ => $"{Digits(count)} {(IsFew(count) ? "حصص" : "حصة")}",
    };

    public static string Stars(int count) => count switch
    {
        1 => "نجمة واحدة",
        2 => "نجمتين",
        _ => $"{Digits(count)} نجوم",
    };

    // 3 to 10, and again 103 to 110.
    private static bool IsFew(int count) => count % 100 is >= 3 and <= 10;

    private static string Digits(int count) => count.ToString(CultureInfo.InvariantCulture);
}
