using GymApp.Common.Application.Messaging;

namespace GymApp.Modules.Identity.Application.Commands.CreateMemberByStaff;

public sealed record CreateMemberByStaffCommand(
    string FirstName,
    string LastName,
    string Phone,
    string? Email,
    string? NationalId = null) : ICommand<CreateMemberByStaffResult>;

/// <param name="UserId">The new member's user id.</param>
/// <param name="InitialPassword">Their first password: told to the desk once, never stored.</param>
public sealed record CreateMemberByStaffResult(Guid UserId, string InitialPassword);
