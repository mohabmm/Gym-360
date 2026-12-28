using GymApp.Common.Application.Messaging;

namespace GymApp.Modules.Identity.Application.Commands.GiveFirstPassword;

/// <param name="GymId">The gym the desk works at; the person must belong to it.</param>
/// <param name="UserId">The member or coach who cannot sign in.</param>
/// <param name="GivenBy">Who at the desk gives it.</param>
/// <param name="Email">Only for someone brought in from an old list with no email: the one they will sign in with.</param>
public sealed record GiveFirstPasswordCommand(Guid GymId, Guid UserId, Guid GivenBy, string? Email) : ICommand<GivenFirstPassword>;

/// <param name="Email">The email the person signs in with.</param>
/// <param name="InitialPassword">Their new password: told to the desk once, never stored.</param>
public sealed record GivenFirstPassword(string Email, string InitialPassword);
