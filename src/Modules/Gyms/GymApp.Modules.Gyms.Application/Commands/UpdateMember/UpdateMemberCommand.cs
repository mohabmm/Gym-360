using GymApp.Common.Application.Messaging;

namespace GymApp.Modules.Gyms.Application.Commands.UpdateMember;

public sealed record UpdateMemberCommand(
    Guid GymId,
    Guid MemberId,
    string? Name,
    string? Phone,
    string? Section) : ICommand
{
    /// <summary>First and last name as they stand in their own boxes. Used instead of <see cref="Name"/>, which older apps send joined.</summary>
    public string? FirstName { get; init; }

    public string? LastName { get; init; }
}
