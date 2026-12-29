using GymApp.Common.Application.Text;

namespace GymApp.Modules.Identity.Application.Common;

/// <summary>The profile fields the staff roster search looks at.</summary>
internal sealed record MemberSearchFields(string? FirstName, string? LastName, string? Email, string? Phone);

/// <summary>
/// What reception typed in the member search box, ready to be matched against a member.
/// A member matches when the term is in their name, email or phone:
/// <list type="bullet">
/// <item>name: the whole term inside "first last", or every word of the term inside the first
/// or the last name (so «أحمد محمد» finds first «أحمد» + last «محمد علي», in either order);</item>
/// <item>spaces do not count: «عبدالرحمن» finds «عبد الرحمن», and the other way round;</item>
/// <item>letters are compared after <see cref="SearchText.Fold"/>, so «احمد» finds «أحمد»;</item>
/// <item>phone: by digits, so "0100 000", «٠١٠٠٠٠٠» and "+20100000" all find "+201000000123".</item>
/// </list>
/// </summary>
internal sealed class MemberSearchTerm
{
    private readonly string _text;
    private readonly string _joined;
    private readonly string[] _words;
    private readonly string[] _phoneDigits;

    private MemberSearchTerm(string text)
    {
        _text = text;
        _joined = Joined(text);
        _words = text.Split(' ', StringSplitOptions.RemoveEmptyEntries);
        _phoneDigits = PhoneDigitForms(text);
    }

    public static MemberSearchTerm Parse(string term) => new(SearchText.Fold(term));

    public bool Matches(MemberSearchFields member) =>
        MatchesName(member) || MatchesEmail(member.Email) || MatchesPhone(member.Phone);

    private bool MatchesName(MemberSearchFields member)
    {
        var first = SearchText.Fold(member.FirstName);
        var last = SearchText.Fold(member.LastName);

        var (firstJoined, lastJoined) = (Joined(first), Joined(last));
        return (firstJoined + lastJoined).Contains(_joined, StringComparison.Ordinal)
            || _words.All(word => firstJoined.Contains(word, StringComparison.Ordinal)
                                  || lastJoined.Contains(word, StringComparison.Ordinal));
    }

    private static string Joined(string text) => text.Replace(" ", string.Empty, StringComparison.Ordinal);

    private bool MatchesEmail(string? email) =>
        SearchText.Fold(email).Contains(_text, StringComparison.Ordinal);

    private bool MatchesPhone(string? phone)
    {
        var stored = SearchText.Digits(phone);
        return _phoneDigits.Any(digits => stored.Contains(digits, StringComparison.Ordinal));
    }

    // A term counts as a phone only when it has digits and no letters. Numbers are stored as
    // "+20" + the number without its leading 0, so a local "010..." is also tried as "10...".
    private static string[] PhoneDigitForms(string text)
    {
        var digits = SearchText.Digits(text);
        if (digits.Length == 0 || text.Any(char.IsLetter))
            return Array.Empty<string>();

        var withoutLeadingZeros = digits.TrimStart('0');
        return withoutLeadingZeros.Length == digits.Length || withoutLeadingZeros.Length == 0
            ? new[] { digits }
            : new[] { digits, withoutLeadingZeros };
    }
}
