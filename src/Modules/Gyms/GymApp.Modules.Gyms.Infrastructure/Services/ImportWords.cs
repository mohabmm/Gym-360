using System.Collections.Frozen;
using GymApp.Common.Application.Text;

namespace GymApp.Modules.Gyms.Infrastructure.Services;

/// <summary>The words Egyptian gyms write in their sheets, and the server's own word for each.</summary>
internal static class ImportWords
{
    public static readonly FrozenDictionary<string, string> Purposes = Words(
        ("Membership", ["اشتراك", "تجديد", "عضوية"]),
        ("SessionPackage", ["باقة", "باقةحصص", "برايفت", "حصص", "تدريبشخصي", "pt", "private"]),
        ("Product", ["منتج", "منتجات"]));

    public static readonly FrozenDictionary<string, string> Sections = Words(
        ("Mens", ["mens", "men", "رجال", "رجالي", "شباب"]),
        ("Womens", ["womens", "women", "ladies", "سيدات", "حريمي", "نساء", "بنات"]),
        ("Mixed", ["mixed", "mix", "مختلط"]));

    /// <summary>The server's word for what is written, or what is written when we do not know it.</summary>
    public static string KnownAs(this string written, FrozenDictionary<string, string> words) =>
        words.GetValueOrDefault(Plain(written), written);

    private static FrozenDictionary<string, string> Words(params (string Known, string[] Written)[] groups) =>
        groups.SelectMany(group => group.Written.Select(word => (Written: Plain(word), group.Known)))
            .ToFrozenDictionary(pair => pair.Written, pair => pair.Known);

    // One spelling for سيدة / سيده, and no spaces or dashes: "باقة حصص" is «باقه-حصص».
    private static string Plain(string word) => string.Concat(SearchText.Fold(word).Where(char.IsLetter));
}
