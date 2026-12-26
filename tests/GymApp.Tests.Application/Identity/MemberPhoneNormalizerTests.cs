using GymApp.Modules.Identity.Application.Common;
using GymApp.Modules.Identity.Domain.ValueObjects;

namespace GymApp.Tests.Application.Identity;

public class MemberPhoneNormalizerTests
{
    // Reception types on an Arabic keyboard: «٠١٠٠١٥٩٦١٨٩» used to be refused as invalid because
    // the Arabic-Indic (and Persian) digits were never written as 0-9.
    [Theory]
    [InlineData("01001596189")]
    [InlineData("+201001596189")]
    [InlineData("00201001596189")]
    [InlineData("1001596189")]
    [InlineData("010 0159-6189")]
    [InlineData("٠١٠٠١٥٩٦١٨٩")]
    [InlineData("+٢٠١٠٠١٥٩٦١٨٩")]
    [InlineData("٠٠٢٠١٠٠١٥٩٦١٨٩")]
    [InlineData("۰۱۰۰۱۵۹۶۱۸۹")]
    [InlineData("٠١٠ ٠١٥٩ ٦١٨٩")]
    [InlineData("010٠١٥٩٦١٨٩")]
    public void Normalize_AnySpellingOfTheSameEgyptianMobile_GivesOneStoredForm(string typed)
    {
        var normalized = MemberPhoneNormalizer.Normalize(typed);

        normalized.Should().Be("+201001596189");
        PhoneNumber.Create(normalized).IsSuccess.Should().BeTrue();
    }

    // Members with a foreign number keep it: only an Egyptian mobile gets +20 put in front.
    [Theory]
    [InlineData("00966501234567", "+966501234567")]
    [InlineData("+966501234567", "+966501234567")]
    [InlineData("966501234567", "+966501234567")]
    [InlineData("5551234567", "+5551234567")]
    [InlineData("15551234567", "+15551234567")]
    public void Normalize_ForeignNumber_IsNotTurnedIntoAnEgyptianOne(string typed, string stored) =>
        MemberPhoneNormalizer.Normalize(typed).Should().Be(stored);

    [Theory]
    [InlineData(null)]
    [InlineData("")]
    [InlineData("   ")]
    public void NormalizeOrPlaceholder_NoPhone_GivesAValidStandInThatIsNotAnEgyptianNumber(string? typed)
    {
        var standIn = MemberPhoneNormalizer.NormalizeOrPlaceholder(typed, "sara@example.com");

        standIn.Should().StartWith("+999");
        PhoneNumber.Create(standIn).IsSuccess.Should().BeTrue();
    }

    [Fact]
    public void NormalizeOrPlaceholder_RealPhone_IsKept() =>
        MemberPhoneNormalizer.NormalizeOrPlaceholder(" 01001596189 ", "sara@example.com").Should().Be("+201001596189");
}
