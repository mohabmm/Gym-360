using System.Globalization;
using System.Text;

namespace GymApp.Modules.Training.Application.Exercises;

/// <summary>
/// The words of a name or a search as they are compared: lower case, no marks or punctuation, one form
/// of alef, taa marbuta and yaa, and no «ال»: «السحب العالي» and «سحب عالي» are the same two words.
/// </summary>
internal static class PlainWords
{
    private const int ShortestWithArticle = 4;

    public static IReadOnlyList<string> Of(string? text)
    {
        var plain = new StringBuilder();
        foreach (var letter in (text ?? string.Empty).Normalize(NormalizationForm.FormC))
        {
            if (Plain(letter) is { } kept)
                plain.Append(kept);
        }

        return plain.ToString()
            .Split(' ', StringSplitOptions.RemoveEmptyEntries)
            .Select(WithoutArticle)
            .ToList();
    }

    private static string WithoutArticle(string word) =>
        word.Length >= ShortestWithArticle && word.StartsWith("ال", StringComparison.Ordinal) ? word[2..] : word;

    /// <summary>Null for what is written but not said: the harakat and the tatweel.</summary>
    private static char? Plain(char letter) => letter switch
    {
        'أ' or 'إ' or 'آ' or 'ٱ' => 'ا',
        'ة' => 'ه',
        'ى' => 'ي',
        'ـ' => null,
        _ when char.IsLetterOrDigit(letter) => char.ToLowerInvariant(letter),
        _ when char.GetUnicodeCategory(letter) == UnicodeCategory.NonSpacingMark => null,
        _ => ' ',
    };
}
