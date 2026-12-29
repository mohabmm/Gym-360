using GymApp.Modules.Progress.Application.SuccessStories;

namespace GymApp.Tests.Application.Progress;

/// <summary>The name shown under a success story: the first name and one letter of the family's.</summary>
public sealed class ShortNameTests
{
    // «محمود عبد الرحمن» was shown as «محمود ا.»: the first letter of "الرحمن", which says nothing.
    [Theory]
    [InlineData("محمود عبد الرحمن", "محمود ع.")]
    [InlineData("محمود عبدالرحمن", "محمود ع.")]
    [InlineData("سارة محمد أبو العلا", "سارة أ.")]
    [InlineData("محمد السيد", "محمد س.")]
    [InlineData("Ahmed Abdel Rahman", "Ahmed A.")]
    [InlineData("Ahmed El-Sayed", "Ahmed S.")]
    [InlineData("محمد ال", "محمد ا.")]
    [InlineData("عبد الرحمن", "عبد الرحمن")]
    [InlineData("عبد الرحمن حسن", "عبد الرحمن ح.")]
    [InlineData("منى", "منى")]
    public void It_starts_the_family_name_as_people_say_it(string fullName, string shown) =>
        ShortName.Of(fullName).Should().Be(shown);
}
