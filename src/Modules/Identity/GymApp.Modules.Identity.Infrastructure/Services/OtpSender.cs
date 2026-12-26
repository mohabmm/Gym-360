using System.Net;
using System.Net.Mail;
using GymApp.Modules.Identity.Application.Common;
using GymApp.Modules.Identity.Application.Contracts;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging;

namespace GymApp.Modules.Identity.Infrastructure.Services;

/// <summary>
/// Sends OTP codes via SMTP email when configured, or logs them (dev/test).
/// Set Otp:Provider = "Smtp" and configure Otp:Smtp:* in appsettings for email delivery.
/// In development (Otp:Provider = "Log"), the code is written to the application log.
/// </summary>
internal sealed class OtpSender : IOtpSender
{
    private readonly IConfiguration _configuration;
    private readonly ILogger<OtpSender> _logger;

    public OtpSender(IConfiguration configuration, ILogger<OtpSender> logger)
    {
        _configuration = configuration;
        _logger = logger;
    }

    public async Task SendAsync(OtpMessage message, CancellationToken cancellationToken = default)
    {
        var provider = _configuration["Otp:Provider"] ?? "Log";

        if (provider.Equals("Smtp", StringComparison.OrdinalIgnoreCase))
        {
            await SendViaSmtpAsync(message, cancellationToken);
        }
        else
        {
            _logger.LogInformation(
                "[OTP-DEV] Recipient={Recipient} Purpose={Purpose} Code={Code}",
                message.Recipient, message.Purpose, message.Code);
        }
    }

    private async Task SendViaSmtpAsync(OtpMessage otp, CancellationToken cancellationToken)
    {
        var settings = SmtpSettings.Load(_configuration);

        var (subject, body) = OtpEmailContent.Build(otp);

        using var client = CreateSmtpClient(settings);

        using var message = new MailMessage
        {
            From = new MailAddress(settings.From, settings.FromName),
            Subject = subject,
            Body = body,
            IsBodyHtml = true
        };
        message.To.Add(otp.Recipient);

        await client.SendMailAsync(message, cancellationToken);

        _logger.LogInformation(
            "[OTP] Email sent to {Recipient} for purpose {Purpose}",
            otp.Recipient, otp.Purpose);
    }

    private static SmtpClient CreateSmtpClient(SmtpSettings settings) => new(settings.Host, settings.Port)
    {
        EnableSsl = settings.UseSsl,
        Credentials = string.IsNullOrEmpty(settings.Username)
            ? CredentialCache.DefaultNetworkCredentials
            : new NetworkCredential(settings.Username, settings.Password)
    };

    /// <summary>Otp:Smtp:* configuration with its defaults applied.</summary>
    private sealed record SmtpSettings
    {
        public required string Host { get; init; }
        public required int Port { get; init; }
        public required bool UseSsl { get; init; }
        public required string Username { get; init; }
        public required string Password { get; init; }
        public required string From { get; init; }
        public required string FromName { get; init; }

        public static SmtpSettings Load(IConfiguration configuration) => new()
        {
            Host = configuration["Otp:Smtp:Host"]
                ?? throw new InvalidOperationException("Otp:Smtp:Host is not configured."),
            Port = int.Parse(configuration["Otp:Smtp:Port"] ?? "587"),
            UseSsl = bool.Parse(configuration["Otp:Smtp:UseSsl"] ?? "true"),
            Username = configuration["Otp:Smtp:Username"] ?? string.Empty,
            Password = configuration["Otp:Smtp:Password"] ?? string.Empty,
            From = configuration["Otp:Smtp:From"] ?? "noreply@gymapp.com",
            FromName = configuration["Otp:Smtp:FromName"] ?? OtpEmailContent.ProductName
        };
    }
}
