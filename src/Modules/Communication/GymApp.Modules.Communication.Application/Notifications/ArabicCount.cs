using System.Globalization;

namespace GymApp.Modules.Communication.Application.Notifications;

/// <summary>A number with the word it counts, in the form Arabic uses for that number.</summary>
internal static class ArabicCount
{
    public static string Days(int count) => $"{Digits(count)} {(count is >= 3 and <= 10 ? "أيام" : "يوم")}";

    public static string Stars(int count) => count switch
    {
        1 => "نجمة واحدة",
        2 => "نجمتين",
        _ => $"{Digits(count)} نجوم",
    };

    private static string Digits(int count) => count.ToString(CultureInfo.InvariantCulture);
}
