using GymApp.Common.Application.Text;
using GymApp.Modules.Identity.Application.Common;

namespace GymApp.Tests.Application.Identity;

/// <summary>
/// Reception finds members by typing. The old match compared the raw term with first name, last
/// name, email and phone one at a time, so «أحمد محمد» (first + last) found nobody and «احمد»
/// did not find «أحمد».
/// </summary>
public class MemberSearchTermTests
{
    private static readonly MemberSearchFields Ahmed =
        new("أحمد", "محمد علي", "ahmed.ali@example.com", "+201000000123");

    private static readonly MemberSearchFields Fatma =
        new("فاطمة", "مصطفى", "Fatma@Example.com", "+201234567890");

    private static bool Finds(string term, MemberSearchFields member) =>
        MemberSearchTerm.Parse(term).Matches(member);

    [Theory]
    [InlineData("أحمد", "احمد")]
    [InlineData("إبراهيم", "ابراهيم")]
    [InlineData("آمال", "امال")]
    [InlineData("فاطمة", "فاطمه")]
    [InlineData("مصطفى", "مصطفي")]
    [InlineData("محـــمد", "محمد")]
    [InlineData("مُحَمَّد", "محمد")]
    [InlineData("  Ahmed   ALI ", "ahmed ali")]
    [InlineData("٠١٠٠", "0100")]
    [InlineData("۰۱۲", "012")]
    public void Fold_WritesVariantsOfTheSameTextTheSameWay(string text, string expected) =>
        SearchText.Fold(text).Should().Be(expected);

    // Egyptians write these names with and without the space; the desk then added him a second time.
    [Theory]
    [InlineData("عبدالرحمن", "عبد الرحمن", "الشناوي")]
    [InlineData("عبد الرحمن", "عبدالرحمن", "الشناوي")]
    [InlineData("عبدالله الشناوي", "عبد الله", "الشناوي")]
    [InlineData("ابوبكر", "أبو بكر", "حسن")]
    [InlineData("رؤوف", "رووف", "حسن")]
    [InlineData("وايل", "وائل", "حسن")]
    public void Matches_a_name_written_with_or_without_its_space(string term, string first, string last) =>
        Finds(term, new MemberSearchFields(first, last, null, null)).Should().BeTrue();

    [Theory]
    [InlineData("أحمد محمد")]          // first + start of last: the reported case
    [InlineData("احمد محمد علي")]      // the full name, typed without hamza
    [InlineData("احمد")]               // no hamza finds «أحمد»
    [InlineData("أَحْمَد")]              // with diacritics
    [InlineData("علي أحمد")]           // words in the other order
    [InlineData("حمد عل")]             // parts of words
    [InlineData("AHMED.ALI")]          // email, any case
    [InlineData("01000000123")]        // local phone form against the stored +20 form
    [InlineData("٠١٠٠٠٠٠٠١٢٣")]        // typed on an Arabic keyboard
    [InlineData("0100 000-0123")]
    [InlineData("+20100000")]
    [InlineData("0123")]
    [InlineData("0")]                  // one 0 is in every number: still a phone search
    public void Matches_TermThatNamesTheMember_FindsThem(string term) =>
        Finds(term, Ahmed).Should().BeTrue();

    [Theory]
    [InlineData("أحمد مصطفى")]         // one word matches, the other does not
    [InlineData("محمود")]
    [InlineData("0111")]
    [InlineData("مصطفى 0100")]         // a name with a number is a name search: not every 0100 member
    [InlineData("zzz-no-such-member-zzz")]
    public void Matches_TermThatDoesNotNameTheMember_SkipsThem(string term) =>
        Finds(term, Ahmed).Should().BeFalse();

    [Theory]
    [InlineData("فاطمه")]
    [InlineData("فاطمة مصطفي")]
    [InlineData("مصطفى")]
    [InlineData("fatma@example")]
    public void Matches_TaMarbutaAndAlefMaqsura_CompareEqualOnBothSides(string term) =>
        Finds(term, Fatma).Should().BeTrue();

    [Fact]
    public void Matches_MemberWithMissingFields_DoesNotThrow() =>
        Finds("احمد", new MemberSearchFields("أحمد", null, null, null)).Should().BeTrue();

    // "00" finds only numbers with 00 in them. It must not turn into "find everyone".
    [Fact]
    public void Matches_OnlyZeros_LooksForThoseZeros()
    {
        Finds("00", Ahmed).Should().BeTrue("+201000000123 has 00");
        Finds("00", Fatma).Should().BeFalse();
    }
}
