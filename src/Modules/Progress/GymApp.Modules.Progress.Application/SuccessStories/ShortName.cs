namespace GymApp.Modules.Progress.Application.SuccessStories;

/// <summary>
/// "First name + initial" as people say it: «محمود عبد الرحمن» is «محمود ع.», «محمد السيد» is «محمد س.».
/// </summary>
internal static class ShortName
{
    /// <summary>The first half of a name written as two words.</summary>
    private static readonly HashSet<string> Openings = new(StringComparer.OrdinalIgnoreCase)
    {
        "عبد", "أبو", "ابو", "Abd", "Abdel", "Abdul", "Abo", "Abu",
    };

    private static readonly string[] Articles = ["ال", "El-", "Al-"];

    /// <summary>Null when the name is unknown.</summary>
    public static string? Of(string? fullName)
    {
        var names = Names(fullName ?? string.Empty);
        return names.Count switch
        {
            0 => null,
            1 => names[0],
            _ => $"{names[0]} {Initial(names[^1])}.",
        };
    }

    private static List<string> Names(string fullName)
    {
        var names = new List<string>();
        foreach (var word in fullName.Split(' ', StringSplitOptions.RemoveEmptyEntries))
        {
            if (names.Count > 0 && Openings.Contains(names[^1]))
                names[^1] = $"{names[^1]} {word}";
            else
                names.Add(word);
        }

        return names;
    }

    private static char Initial(string name)
    {
        var article = Articles.FirstOrDefault(a => name.Length > a.Length + 1 && name.StartsWith(a, StringComparison.OrdinalIgnoreCase));
        return article is null ? name[0] : name[article.Length];
    }
}
