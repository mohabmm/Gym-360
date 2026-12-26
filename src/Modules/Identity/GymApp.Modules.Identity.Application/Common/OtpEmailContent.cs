using GymApp.Modules.Identity.Application.Contracts;
using GymApp.Modules.Identity.Domain.Enums;

namespace GymApp.Modules.Identity.Application.Common;

/// <summary>Subject and HTML body of the mail that carries a one-time code.</summary>
internal static class OtpEmailContent
{
    public const string ProductName = "Gym 360";

    public static (string Subject, string Body) Build(OtpMessage message)
    {
        var purposeLabel = PurposeLabel(message.Purpose);
        var minutes = (int)Math.Round(message.ValidFor.TotalMinutes);

        var subject = $"{ProductName} — {purposeLabel} Code: {message.Code}";
        var body = $"""
            <div dir="ltr" style="font-family:sans-serif;max-width:480px;margin:0 auto">
              <h2 style="color:#1a1a2e">{ProductName} {purposeLabel}</h2>
              <p>Your verification code is:</p>
              <div style="font-size:32px;font-weight:bold;letter-spacing:8px;color:#c41e3a;
                          padding:16px;background:#f5f5f5;text-align:center;border-radius:8px">
                {message.Code}
              </div>
              <p style="color:#666;font-size:13px">This code expires in {minutes} minutes. Do not share it.</p>
              <hr/>
              <p style="color:#999;font-size:11px">{ProductName} — Fitness Management Platform</p>
            </div>
            """;

        return (subject, body);
    }

    private static string PurposeLabel(OtpPurpose purpose) => purpose switch
    {
        OtpPurpose.PasswordReset => "Password Reset",
        OtpPurpose.EmailVerification => "Email Verification",
        OtpPurpose.PhoneVerification => "Phone Verification",
        _ => "Verification"
    };
}
