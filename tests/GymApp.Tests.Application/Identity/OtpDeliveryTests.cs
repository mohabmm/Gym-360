using GymApp.Modules.Identity.Application.Abstractions;
using GymApp.Modules.Identity.Application.Commands.ForgotPassword;
using GymApp.Modules.Identity.Application.Commands.SendOtp;
using GymApp.Modules.Identity.Application.Contracts;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.Repositories;
using GymApp.Modules.Identity.Domain.ValueObjects;

namespace GymApp.Tests.Application.Identity;

/// <summary>
/// What the handlers hand to the sender must match the code they stored: the purpose (as the
/// enum, not a free string the sender has to guess) and the real lifetime of the code.
/// </summary>
public class OtpDeliveryTests
{
    private readonly IUserRepository _users = Substitute.For<IUserRepository>();
    private readonly IOtpCodeRepository _otpCodes = Substitute.For<IOtpCodeRepository>();
    private readonly IIdentityUnitOfWork _unitOfWork = Substitute.For<IIdentityUnitOfWork>();
    private readonly IOtpSender _sender = Substitute.For<IOtpSender>();
    private readonly User _user = AdminUserManagementTestData.NewUser();
    private OtpCode? _stored;
    private OtpMessage? _sent;

    public OtpDeliveryTests()
    {
        _users.GetByEmailAsync(Arg.Any<Email>(), Arg.Any<CancellationToken>()).Returns(_user);
        _users.GetByIdAsync(_user.Id, Arg.Any<CancellationToken>()).Returns(_user);
        _otpCodes.AddAsync(Arg.Do<OtpCode>(c => _stored = c), Arg.Any<CancellationToken>());
        _sender.SendAsync(Arg.Do<OtpMessage>(m => _sent = m), Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task ForgotPassword_SendsAPasswordResetCodeValidForFifteenMinutes()
    {
        var sut = new ForgotPasswordCommandHandler(_users, _otpCodes, _unitOfWork, _sender);

        var result = await sut.Handle(new ForgotPasswordCommand(_user.Email.Value), CancellationToken.None);

        result.IsSuccess.Should().BeTrue();
        AssertSentMatchesStored(OtpPurpose.PasswordReset, TimeSpan.FromMinutes(15));
    }

    [Theory]
    [InlineData("PasswordReset", OtpPurpose.PasswordReset)]
    [InlineData("emailverification", OtpPurpose.EmailVerification)]
    public async Task SendOtp_SendsTheParsedPurposeAndTenMinutes(string requested, OtpPurpose expected)
    {
        var sut = new SendOtpCommandHandler(_users, _otpCodes, _unitOfWork, _sender);

        var result = await sut.Handle(new SendOtpCommand(_user.Id, requested), CancellationToken.None);

        result.IsSuccess.Should().BeTrue();
        AssertSentMatchesStored(expected, TimeSpan.FromMinutes(10));
    }

    // Five codes an hour, so nobody can flood a member's inbox.
    [Theory]
    [InlineData(4, true)]
    [InlineData(5, false)]
    public async Task SendOtp_StopsAfterFiveCodesInAnHour(int alreadySent, bool sends)
    {
        _otpCodes.GetCountInWindowAsync(_user.Id, OtpPurpose.EmailVerification, TimeSpan.FromHours(1), Arg.Any<CancellationToken>())
            .Returns(alreadySent);

        await new SendOtpCommandHandler(_users, _otpCodes, _unitOfWork, _sender)
            .Handle(new SendOtpCommand(_user.Id, "EmailVerification"), CancellationToken.None);

        (_sent is not null).Should().Be(sends);
    }

    private void AssertSentMatchesStored(OtpPurpose purpose, TimeSpan validFor)
    {
        _stored.Should().NotBeNull();
        _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>()); // or the code we emailed never works
        _sent.Should().Be(new OtpMessage(_user.Email.Value, _stored!.Code, purpose, validFor));
        _stored.Purpose.Should().Be(purpose);
        (_stored.ExpiresAt - _stored.CreatedAt).Should().BeCloseTo(validFor, TimeSpan.FromSeconds(5));
    }
}
