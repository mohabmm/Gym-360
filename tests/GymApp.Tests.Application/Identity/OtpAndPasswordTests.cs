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
        _hasher.Hash("New-pass-1").Returns("new-hash");
        _hasher.Verify("Old-pass-1", "hashed").Returns(true);
    }

    private OtpCode CodeSent(OtpPurpose purpose, int minutesLeft = 10)
    {
        var code = OtpCode.Create(_user.Id, Code, purpose, TimeSpan.FromMinutes(minutesLeft));
        _codes.GetLatestAsync(_user.Id, purpose, Arg.Any<CancellationToken>()).Returns(code);
        return code;
    }

    private static string Outcome(Result result) => result.IsSuccess ? "ok" : result.Error.Code;

    private async Task<string> VerifyAsync(string typed) =>
        Outcome(await new VerifyOtpCommandHandler(_users, _codes, _unitOfWork)
            .Handle(new VerifyOtpCommand(_user.Id, typed, "EmailVerification"), CancellationToken.None));

    private async Task<string> ResetAsync(string typed) =>
        Outcome(await new ResetPasswordCommandHandler(_users, _codes, _unitOfWork, _hasher)
            .Handle(new ResetPasswordCommand(_user.Email.Value, typed, "New-pass-1"), CancellationToken.None));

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

        (await VerifyAsync(Code)).Should().Be("ok");
        (await VerifyAsync(Code)).Should().Be("User.InvalidOtp");

        _user.Status.Should().Be(UserStatus.Active);
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    // Verifying needs no sign-in, so a suspended person holding a code could switch themselves back on.
    [Fact]
    public async Task A_suspended_account_is_not_opened_by_a_code()
    {
        CodeSent(OtpPurpose.EmailVerification);
        _user.Suspend();

        (await VerifyAsync(Code)).Should().Be("User.AccountSuspended");

        _user.Status.Should().Be(UserStatus.Suspended);
        await NothingShouldBeSavedAsync();
    }

    [Theory]
    [InlineData("000000", 10, "User.InvalidOtp")]
    [InlineData(Code, -1, "User.OtpExpired")]
    public async Task A_wrong_or_expired_code_opens_nothing(string typed, int minutesLeft, string error)
    {
        _user.MarkDeleted();
        CodeSent(OtpPurpose.EmailVerification, minutesLeft);

        (await VerifyAsync(typed)).Should().Be(error);

        _user.Status.Should().Be(UserStatus.Deleted);
        await NothingShouldBeSavedAsync();
    }

    [Fact]
    public async Task The_right_code_sets_the_new_password_once()
    {
        CodeSent(OtpPurpose.PasswordReset);

        (await ResetAsync(Code)).Should().Be("ok");
        (await ResetAsync(Code)).Should().Be("User.InvalidOtp");

        _user.PasswordHash.Should().Be("new-hash");
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Theory]
    [InlineData("000000", 10, "User.InvalidOtp")]
    [InlineData(Code, -1, "User.OtpExpired")]
    public async Task A_wrong_or_expired_code_leaves_the_password_alone(string typed, int minutesLeft, string error)
    {
        CodeSent(OtpPurpose.PasswordReset, minutesLeft);

        (await ResetAsync(typed)).Should().Be(error);

        _user.PasswordHash.Should().Be("hashed");
        await NothingShouldBeSavedAsync();
    }

    // A code sent to confirm the email is not a code to change the password.
    [Fact]
    public async Task A_code_for_something_else_does_not_reset_the_password()
    {
        CodeSent(OtpPurpose.EmailVerification);

        (await ResetAsync(Code)).Should().Be("User.InvalidOtp");
    }

    [Theory]
    [InlineData("Old-pass-1", "ok", "new-hash")]
    [InlineData("wrong", "User.InvalidCredentials", "hashed")]
    public async Task Changing_the_password_needs_the_current_one(string current, string outcome, string hash)
    {
        (await ChangeAsync(current)).Should().Be(outcome);

        _user.PasswordHash.Should().Be(hash);
        await _unitOfWork.Received(outcome == "ok" ? 1 : 0).SaveChangesAsync(Arg.Any<CancellationToken>());
    }
}
