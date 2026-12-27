using System.Globalization;
using System.Text;

namespace GymApp.Modules.Nutrition.Application.Queries.SearchFoodDatabase;

/// <summary>
/// A food's name as people type it: "جبنه" is "جبنة", "ارز" is "أرز", "كشرى" is "كشري", with or
/// without the small vowel marks, in any case of Latin letters.
/// </summary>
internal static class FoodWords
{
    public static string Plain(string text)
    {
        var plain = new StringBuilder(text.Length);
        foreach (var letter in text.Trim())
            if (CharUnicodeInfo.GetUnicodeCategory(letter) != UnicodeCategory.NonSpacingMark)
                plain.Append(Plain(letter));
        return plain.ToString();
    }

    private static char Plain(char letter) => letter switch
    {
        'أ' or 'إ' or 'آ' => 'ا',
        'ة' => 'ه',
        'ى' => 'ي',
        _ => char.ToLowerInvariant(letter),
    };
}
