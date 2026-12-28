using System.Collections.Frozen;

namespace GymApp.Modules.Gyms.Infrastructure.Services;

/// <summary>The words Egyptian gyms write in their sheets, and the server's own word for each.</summary>
internal static class ImportWords
{
    public static readonly FrozenDictionary<string, string> PaymentMethods = Words(
        ("Cash", ["cash", "كاش", "نقدي", "نقدا", "نقد"]),
        ("Card", ["card", "visa", "mastercard", "creditcard", "فيزا", "بطاقة", "كارت", "كارد"]),
        ("BankTransfer", ["banktransfer", "transfer", "bank", "تحويل", "تحويلبنكي", "بنك"]),
        ("Online", ["online", "wallet", "instapay", "vodafonecash", "انستاباي", "انستا", "محفظة", "فودافونكاش", "اونلاين"]));

    public static readonly FrozenDictionary<string, string> Purposes = Words(
        ("Membership", ["اشتراك", "تجديد", "عضوية"]),
        ("SessionPackage", ["باقة", "باقةحصص", "برايفت", "حصص", "تدريبشخصي", "pt", "private"]),
        ("Product", ["منتج", "منتجات"]));

    public static readonly FrozenDictionary<string, string> Genders = Words(
        ("Male", ["ذكر", "راجل", "رجل", "ولد", "m"]),
        ("Female", ["انثي", "ست", "بنت", "سيدة", "f"]));

    public static readonly FrozenDictionary<string, string> Sections = Words(
        ("Mens", ["mens", "men", "رجال", "رجالي", "شباب"]),
        ("Womens", ["womens", "women", "ladies", "سيدات", "حريمي", "نساء", "بنات"]),
        ("Mixed", ["mixed", "mix", "مختلط"]));

    /// <summary>The server's word for what is written, or null when it is not one we know.</summary>
    public static string? In(this string? written, FrozenDictionary<string, string> words) =>
        written is not null && words.TryGetValue(Plain(written), out var known) ? known : null;

    /// <summary>The server's word for what is written, or what is written when we do not know it.</summary>
    public static string KnownAs(this string written, FrozenDictionary<string, string> words) => written.In(words) ?? written;

    private static FrozenDictionary<string, string> Words(params (string Known, string[] Written)[] groups) =>
        groups.SelectMany(group => group.Written.Select(word => (Written: Plain(word), group.Known)))
            .ToFrozenDictionary(pair => pair.Written, pair => pair.Known);

    // One spelling for أنثى / انثي, سيدة / سيده and "bank transfer" / "Bank-Transfer".
    private static string Plain(string word) =>
        string.Concat(word.ToLowerInvariant().Where(char.IsLetter).Select(OneSpelling));

    private static char OneSpelling(char letter) => letter switch
    {
        'أ' or 'إ' or 'آ' => 'ا',
        'ى' => 'ي',
        'ة' => 'ه',
        _ => letter,
    };
}
