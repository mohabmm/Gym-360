using GymApp.Common.Domain;
using GymApp.Modules.Identity.Application.Abstractions;
using GymApp.Modules.Identity.Application.Commands.ChangePassword;
using GymApp.Modules.Identity.Application.Commands.ResetPassword;
using GymApp.Modules.Identity.Application.Commands.VerifyOtp;
using GymApp.Modules.Identity.Application.Contracts;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.Repositories;
using GymApp.Modules.Identity.Domain.ValueObjects;

namespace GymApp.Tests.Application.Identity;

/// <summary>
/// The code we email opens an account or sets a new password only when it is the right code, still
/// valid and not used before.
/// </summary>
public class OtpAndPasswordTests
{
    private const string Code = "482913";

    private readonly IUserRepository _users = Substitute.For<IUserRepository>();
    private readonly IOtpCodeRepository _codes = Substitute.For<IOtpCodeRepository>();
    private readonly IIdentityUnitOfWork _unitOfWork = Substitute.For<IIdentityUnitOfWork>();
    private readonly IPasswordHasher _hasher = Substitute.For<IPasswordHasher>();
    private readonly User _user = AdminUserManagementTestData.NewUser();

    public OtpAndPasswordTests()
    {
        _users.GetByIdAsync(_user.Id, Arg.Any<CancellationToken>()).Returns(_user);
        _users.GetByEmailAsync(_user.Email, Arg.Any<CancellationToken>()).Returns(_user);
        _users.GetByIdWithRefreshTokensAsync(_user.Id, Arg.Any<CancellationToken>()).Returns(_user);
        _hasher.Hash("New-pass-1").Returns("new-hash");
        _hasher.Verify("Old-pass-1", "hashed").Returns(true);
    }

    /// <summary>What someone types, how long the code we sent is still valid, and what they are told.</summary>
    public sealed record CodeEntry(string Typed, int MinutesLeft, string Outcome);

    public static TheoryData<CodeEntry> WrongOrExpired => new()
    {
        new CodeEntry("000000", MinutesLeft: 10, "User.InvalidOtp"),
        new CodeEntry(Code, MinutesLeft: -1, "User.OtpExpired"),
    };

    private static readonly CodeEntry RightCode = new(Code, MinutesLeft: 10, "ok");

    private OtpCode CodeSent(OtpPurpose purpose, CodeEntry? entry = null)
    {
        var validFor = TimeSpan.FromMinutes((entry ?? RightCode).MinutesLeft);
        var code = OtpCode.Create(_user.Id, Code, purpose, validFor);
        _codes.GetLatestAsync(_user.Id, purpose, Arg.Any<CancellationToken>()).Returns(code);
        return code;
    }

    private static string Outcome(Result result) => result.IsSuccess ? "ok" : result.Error.Code;

    private async Task<string> VerifyAsync(CodeEntry entry) =>
        Outcome(await new VerifyOtpCommandHandler(_users, _codes, _unitOfWork)
            .Handle(new VerifyOtpCommand(_user.Id, entry.Typed, "EmailVerification"), CancellationToken.None));

    private async Task<string> ResetAsync(CodeEntry entry) =>
        Outcome(await new ResetPasswordCommandHandler(_users, _codes, _unitOfWork, _hasher, Substitute.For<ISignInTries>())
            .Handle(new ResetPasswordCommand(_user.Email.Value, entry.Typed, "New-pass-1"), CancellationToken.None));

    private async Task<string> ChangeAsync(string current) =>
        Outcome(await new ChangePasswordCommandHandler(_users, _unitOfWork, _hasher)
            .Handle(new ChangePasswordCommand(_user.Id, current, "New-pass-1"), CancellationToken.None));

    private Task NothingShouldBeSavedAsync() => _unitOfWork.DidNotReceiveWithAnyArgs().SaveChangesAsync(default);

    // Q15: a member who deleted their account gets it back by confirming with a code.
    [Fact]
    public async Task The_right_code_opens_the_account_and_cannot_be_used_twice()
    {
        _user.MarkDeleted();
        var code = CodeSent(OtpPurpose.EmailVerification);
        code.IsUsed.Should().BeFalse("a code just sent is ready to use");

        (await VerifyAsync(RightCode)).Should().Be("ok");
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
        (await VerifyAsync(RightCode)).Should().Be("User.InvalidOtp");

        _user.Status.Should().Be(UserStatus.Active);
    }

    // Verifying needs no sign-in, so a suspended person holding a code could switch themselves back on.
    [Fact]
    public async Task A_suspended_account_is_not_opened_by_a_code()
    {
        CodeSent(OtpPurpose.EmailVerification);
        _user.Suspend();

        (await VerifyAsync(RightCode)).Should().Be("User.AccountSuspended");

        _user.Status.Should().Be(UserStatus.Suspended);
        await NothingShouldBeSavedAsync();
    }

    [Theory]
    [MemberData(nameof(WrongOrExpired))]
    public async Task A_wrong_or_expired_code_opens_nothing(CodeEntry entry)
    {
        _user.MarkDeleted();
        CodeSent(OtpPurpose.EmailVerification, entry);

        (await VerifyAsync(entry)).Should().Be(entry.Outcome);

        _user.Status.Should().Be(UserStatus.Deleted);
    }

    [Fact]
    public async Task The_right_code_sets_the_new_password_once()
    {
        CodeSent(OtpPurpose.PasswordReset);

        (await ResetAsync(RightCode)).Should().Be("ok");
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
        (await ResetAsync(RightCode)).Should().Be("User.InvalidOtp");

        _user.PasswordHash.Should().Be("new-hash");
    }

    [Theory]
    [MemberData(nameof(WrongOrExpired))]
    public async Task A_wrong_or_expired_code_leaves_the_password_alone(CodeEntry entry)
    {
        CodeSent(OtpPurpose.PasswordReset, entry);

        (await ResetAsync(entry)).Should().Be(entry.Outcome);

        _user.PasswordHash.Should().Be("hashed");
    }

    // Whoever knew the old password stayed signed in on their phone after the owner set a new one.
    [Fact]
    public async Task A_new_password_by_code_signs_every_phone_out()
    {
        CodeSent(OtpPurpose.PasswordReset);
        var phone = RefreshToken.Create("another-phone", DateTime.UtcNow.AddDays(30));
        _user.AddRefreshToken(phone);

        await ResetAsync(RightCode);

        phone.IsActive.Should().BeFalse();
    }

    // The code is six digits and stays valid for ten minutes. With no limit, a program could try
    // them all and take over any account by knowing its email.
    [Theory]
    [InlineData(4, "ok", "new-hash")]
    [InlineData(5, "User.InvalidOtp", "hashed")]
    public async Task After_five_wrong_codes_even_the_right_one_does_not_set_a_password(int wrong, string outcome, string password)
    {
        CodeSent(OtpPurpose.PasswordReset);
        for (var i = 0; i < wrong; i++)
            (await ResetAsync(RightCode with { Typed = "000000" })).Should().Be("User.InvalidOtp");
        await _unitOfWork.Received(wrong).SaveChangesAsync(Arg.Any<CancellationToken>());

        (await ResetAsync(RightCode)).Should().Be(outcome);

        _user.PasswordHash.Should().Be(password);
    }

    [Theory]
    [InlineData(4, "ok")]
    [InlineData(5, "User.InvalidOtp")]
    public async Task After_five_wrong_codes_even_the_right_one_does_not_open_the_account(int wrong, string outcome)
    {
        CodeSent(OtpPurpose.EmailVerification);
        for (var i = 0; i < wrong; i++)
            await VerifyAsync(RightCode with { Typed = "000000" });
        await _unitOfWork.Received(wrong).SaveChangesAsync(Arg.Any<CancellationToken>());

        (await VerifyAsync(RightCode)).Should().Be(outcome);
    }

    // A code sent to confirm the email is not a code to change the password.
    [Fact]
    public async Task A_code_for_something_else_does_not_reset_the_password()
    {
        CodeSent(OtpPurpose.EmailVerification);

        (await ResetAsync(RightCode)).Should().Be("User.InvalidOtp");
    }

    [Fact]
    public async Task The_current_password_changes_it_to_the_new_one()
    {
        (await ChangeAsync("Old-pass-1")).Should().Be("ok");

        _user.PasswordHash.Should().Be("new-hash");
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Without_the_current_password_it_is_not_changed()
    {
        (await ChangeAsync("wrong")).Should().Be("User.InvalidCredentials");

        _user.PasswordHash.Should().Be("hashed");
        await NothingShouldBeSavedAsync();
    }
}
