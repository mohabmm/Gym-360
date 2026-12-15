using GymApp.Common.Application.Messaging;

namespace GymApp.Modules.Identity.Application.Commands.UpdateMemberByStaff;

/// <summary>
/// Gym staff correct a member's name or phone. The email is left alone because
/// the member signs in with it.
/// </summary>
public sealed record UpdateMemberByStaffCommand(
    Guid GymId,
    Guid MemberId,
    string? FirstName,
    string? LastName,
    string? Phone) : ICommand;
