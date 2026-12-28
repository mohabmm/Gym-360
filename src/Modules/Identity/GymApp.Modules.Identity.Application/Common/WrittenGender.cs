using GymApp.Common.Application.Text;
using GymApp.Modules.Identity.Domain.Enums;

namespace GymApp.Modules.Identity.Application.Common;

/// <summary>Reads "man" or "woman" the way gyms write it in their own sheets: Arabic, English or one letter.</summary>
internal static class WrittenGender
{
    // As written after SearchText.Fold: «أنثى» is "انثي", «آنسة» is "انسه" and «سيدة» is "سيده".
    private static readonly HashSet<string> Woman =
    [
        "female", "females", "f", "woman", "women", "girl", "girls", "lady", "ladies", "miss", "mrs", "ms",
        "انثي", "اناث", "مؤنث", "انسه", "انسات", "سيده", "سيدات", "ست", "ستات", "بنت", "بنات", "امراه", "نساء", "مدام",
    ];

    private static readonly HashSet<string> Man =
    [
        "male", "males", "m", "man", "men", "boy", "boys", "gentleman", "gentlemen", "gents", "mr",
        "ذكر", "ذكور", "مذكر", "رجل", "رجال", "راجل", "رجاله", "ولد", "اولاد", "شاب", "شباب", "سيد", "استاذ",
    ];

    /// <summary>Null when the cell is empty or says something we do not know.</summary>
    public static Gender? Read(string? written)
    {
        var word = SearchText.Fold(written);
        if (Woman.Contains(word))
            return Gender.Female;
        return Man.Contains(word) ? Gender.Male : null;
    }
}
