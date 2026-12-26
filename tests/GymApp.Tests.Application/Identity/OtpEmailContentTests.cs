using GymApp.Modules.Identity.Application.Common;
using GymApp.Modules.Identity.Application.Contracts;
using GymApp.Modules.Identity.Domain.Enums;

namespace GymApp.Tests.Application.Identity;

/// <summary>
/// The code mail used to say "Verification" for every purpose (the sender matched strings no
/// caller ever sent), always promised 10 minutes (a reset code lives 15) and was signed "GymApp".
/// </summary>
public class OtpEmailContentTests
{
    [Theory]
    [InlineData(OtpPurpose.PasswordReset, 15, "Password Reset")]
    [InlineData(OtpPurpose.EmailVerification, 10, "Email Verification")]
    [InlineData(OtpPurpose.PhoneVerification, 10, "Phone Verification")]
    public void Build_SaysWhatTheCodeIsForAndHowLongItReallyLives(OtpPurpose purpose, int minutes, string label)
    {
        var message = new OtpMessage("mona@example.com", "482913", purpose, TimeSpan.FromMinutes(minutes));

        var (subject, body) = OtpEmailContent.Build(message);

        subject.Should().Be($"Gym 360 — {label} Code: 482913");
        body.Should().Contain($"Gym 360 {label}")
            .And.Contain("482913")
            .And.Contain($"This code expires in {minutes} minutes.")
            .And.Contain("Gym 360 — Fitness Management Platform");
        (subject + body).Should().NotContain("GymApp");
    }
}
