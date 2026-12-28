using GymApp.Modules.Identity.Application.Commands.ChangePassword;
using GymApp.Modules.Identity.Application.Common;

namespace GymApp.Tests.Application.Identity;

/// <summary>The password reception reads out to somebody it just added.</summary>
public class FirstPasswordTests
{
    private static readonly string[] Thousand = Enumerable.Range(0, 1000).Select(_ => FirstPassword.New()).ToArray();

    [Fact]
    public void Nobody_shares_a_first_password() => Thousand.Should().OnlyHaveUniqueItems();

    // Typed on a phone from a voice or a paper: no 0/o, 1/l/i, and no capitals to switch to.
    [Fact]
    public void It_can_be_read_out_and_typed_without_mixing_up_letters() =>
        Thousand.Should().OnlyContain(p => p.Length == 8 && p.All(c => char.IsAsciiLetterLower(c) || char.IsAsciiDigit(c)) && p.IndexOfAny("0o1li".ToCharArray()) < 0);

    [Fact]
    public void It_is_long_enough_for_the_password_rules() =>
        new ChangePasswordCommandValidator().Validate(new ChangePasswordCommand(Guid.NewGuid(), "old", Thousand[0])).IsValid.Should().BeTrue();
}
