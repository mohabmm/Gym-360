using System.Globalization;
using System.Text;

namespace GymApp.Common.Application.Text;

/// <summary>
/// Writes a name (a person's, a food's) or a search term the way people expect search to see it: «أحمد», «احمد» and
/// «أَحْمَد» are one name, and so are «فاطمة»/«فاطمه», «مصطفى»/«مصطفي» and «محـمد»/«محمد».
/// Used on both sides of a match (the typed term and the stored value), in memory.
/// </summary>
public static class SearchText
{
    private const char Tatweel = '\u0640';

    // Letter variants that are typed interchangeably in Egyptian names. Persian yeh/kaf are
    // here because some phone keyboards type them in place of the Arabic letters.
    private static readonly Dictionary<char, char> LetterVariants = new()
    {
        ['أ'] = 'ا', ['إ'] = 'ا', ['آ'] = 'ا', ['ٱ'] = 'ا',
        ['ة'] = 'ه',
        ['ؤ'] = 'و', ['ئ'] = 'ي',
        ['ى'] = 'ي', ['ی'] = 'ي',
        ['ک'] = 'ك'
    };

    public static string Fold(string? text)
    {
        if (string.IsNullOrWhiteSpace(text))
            return string.Empty;

        var folded = new StringBuilder(text.Length);
        foreach (var c in text)
            AppendFolded(folded, c);

        return folded.ToString().TrimEnd();
    }

    /// <summary>Only the digits of the text, written 0-9 (so «٠١٠ ٠١٥» reads "010015").</summary>
    public static string Digits(string? text) =>
        new((text ?? string.Empty).Where(char.IsDigit).Select(ToWesternDigit).ToArray());

    private static void AppendFolded(StringBuilder folded, char c)
    {
        if (IsDropped(c))
            return;

        if (char.IsWhiteSpace(c))
            AppendSingleSpace(folded);
        else
            folded.Append(FoldChar(c));
    }

    // Diacritics (fatha, shadda, sukun, ...) are non-spacing marks; tatweel only stretches a word.
    private static bool IsDropped(char c) =>
        c == Tatweel || CharUnicodeInfo.GetUnicodeCategory(c) == UnicodeCategory.NonSpacingMark;

    // Leading spaces are skipped and runs of spaces become one, so words compare cleanly.
    private static void AppendSingleSpace(StringBuilder folded)
    {
        if (folded.Length > 0 && folded[^1] != ' ')
            folded.Append(' ');
    }

    private static char FoldChar(char c)
    {
        if (char.IsDigit(c))
            return ToWesternDigit(c);

        return LetterVariants.TryGetValue(c, out var plain) ? plain : char.ToLowerInvariant(c);
    }

    private static char ToWesternDigit(char c) => (char)('0' + (int)char.GetNumericValue(c));
}
