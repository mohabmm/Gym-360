using GymApp.Common.Application.Messaging;

namespace GymApp.Modules.Identity.Application.Commands.ChangePassword;

public sealed record ChangePasswordCommand(Guid UserId, string CurrentPassword, string NewPassword) : ICommand
{
    /// <summary>The refresh token of the phone the change is made from: it stays signed in, every other one is signed out.</summary>
    public string? KeepSession { get; init; }
}
