using GymApp.Modules.Identity.Domain.Enums;

namespace GymApp.Modules.Identity.Application.Contracts;

public interface IOtpSender
{
    Task SendAsync(OtpMessage message, CancellationToken cancellationToken = default);
}

/// <summary>
/// One code to deliver. The purpose and how long the code lives travel with it so the
/// message the user reads is built from the same values the code was created with.
/// </summary>
public sealed record OtpMessage(string Recipient, string Code, OtpPurpose Purpose, TimeSpan ValidFor);
