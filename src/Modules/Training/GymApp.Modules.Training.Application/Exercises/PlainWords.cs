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

    /// <summary>Letters people write in more than one way, and the one they are compared as.</summary>
    private static readonly IReadOnlyDictionary<char, char> OneForm = new Dictionary<char, char>
    {
        ['أ'] = 'ا', ['إ'] = 'ا', ['آ'] = 'ا', ['ٱ'] = 'ا', ['ة'] = 'ه', ['ى'] = 'ي',
    };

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

    private static char? Plain(char letter)
    {
        if (IsNotSaid(letter))
            return null;

        return char.IsLetterOrDigit(letter)
            ? OneForm.GetValueOrDefault(letter, char.ToLowerInvariant(letter))
            : ' ';
    }

    /// <summary>What is written but not said: the harakat and the tatweel.</summary>
    private static bool IsNotSaid(char letter) =>
        letter == 'ـ' || char.GetUnicodeCategory(letter) == UnicodeCategory.NonSpacingMark;
}
