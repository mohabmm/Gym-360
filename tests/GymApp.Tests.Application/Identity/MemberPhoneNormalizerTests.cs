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
}
