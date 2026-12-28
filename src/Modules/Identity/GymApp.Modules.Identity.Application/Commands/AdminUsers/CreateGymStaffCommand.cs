using GymApp.Common.Application.Messaging;

namespace GymApp.Modules.Identity.Application.Commands.AdminUsers;

/// <summary>
/// Without a <paramref name="Password"/> they get a first one like members and coaches do. (Older
/// apps and pages still send one that whoever adds them typed.)
/// </summary>
public sealed record CreateGymStaffCommand(
    Guid GymId,
    string Email,
    string? Password,
    string FirstName,
    string LastName,
    string? Phone) : ICommand<CreateGymStaffResult>;

/// <param name="InitialPassword">
/// Said once, for whoever adds them to pass on. Null when they typed it themselves, or when the
/// person already had an account and keeps their own.
/// </param>
public sealed record CreateGymStaffResult(Guid UserId, string? InitialPassword)
{
    /// <summary>Never the password itself: this text can reach a log.</summary>
    public override string ToString() => nameof(CreateGymStaffResult);
}
