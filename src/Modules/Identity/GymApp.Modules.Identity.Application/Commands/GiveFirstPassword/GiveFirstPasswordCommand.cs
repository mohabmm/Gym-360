using GymApp.Common.Application.Messaging;

namespace GymApp.Modules.Identity.Application.Commands.GiveFirstPassword;

/// <param name="UserId">The person who cannot sign in.</param>
/// <param name="By">Who gives it: that decides whom they may give one to.</param>
/// <param name="Email">Only for someone brought in from an old list with no email: the one they will sign in with.</param>
public sealed record GiveFirstPasswordCommand(Guid UserId, PasswordGiver By, string? Email) : ICommand<GivenFirstPassword>;

/// <param name="GymId">The gym they work at; null for the platform's super admin.</param>
public sealed record PasswordGiver(Guid UserId, PasswordGiverRank Rank, Guid? GymId);

/// <summary>From the desk up: each may help the ones below them.</summary>
public enum PasswordGiverRank
{
    /// <summary>Members and coaches.</summary>
    Reception,

    /// <summary>Also the gym's receptionists.</summary>
    Manager,

    /// <summary>Also all the staff of the gym.</summary>
    Owner,

    /// <summary>The gyms' owners, and nobody else: everybody else has somebody at their gym.</summary>
    SuperAdmin,
}

/// <param name="Email">The email the person signs in with.</param>
/// <param name="InitialPassword">Their new password: told to whoever gives it once, never stored.</param>
public sealed record GivenFirstPassword(string Email, string InitialPassword)
{
    /// <summary>Never the password itself: this text can reach a log.</summary>
    public override string ToString() => nameof(GivenFirstPassword);
}
