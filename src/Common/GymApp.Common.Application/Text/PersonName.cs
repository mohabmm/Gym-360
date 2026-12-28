namespace GymApp.Common.Application.Text;

/// <summary>A person's name typed in one box, for the pages that still have only one.</summary>
public static class PersonName
{
    // «عبد الرحمن», «أبو بكر», «أم كلثوم»: the first word is not a name on its own.
    private static readonly HashSet<string> Openings = new(StringComparer.OrdinalIgnoreCase)
    {
        "عبد", "ابو", "ام", "abd", "abdel", "abdul", "abo", "abu",
    };

    // «منة الله», «نور الدين»: the second word belongs to the first.
    private static readonly HashSet<string> Endings = new(StringComparer.OrdinalIgnoreCase)
    {
        "الله", "الدين", "الاسلام", "الهدي", "الزهراء",
    };

    /// <summary>First name and the rest; the rest is empty for a one-word name.</summary>
    public static (string First, string Last) Split(string fullName)
    {
        var words = fullName.Split(' ', StringSplitOptions.RemoveEmptyEntries);
        var firstWords = IsTwoWordName(words) ? 2 : 1;
        return (string.Join(' ', words.Take(firstWords)), string.Join(' ', words.Skip(firstWords)));
    }

    private static bool IsTwoWordName(string[] words) =>
        words.Length > 1 && (Openings.Contains(SearchText.Fold(words[0])) || Endings.Contains(SearchText.Fold(words[1])));
}
