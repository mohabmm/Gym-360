using GymApp.Common.Application.Messaging;

namespace GymApp.Modules.Gyms.Application.Commands.StaffLeaves;

/// <summary>A receptionist or manager no longer works at the gym («ساب الجيم»).</summary>
public sealed record StaffLeavesCommand(Guid GymId, Guid UserId, LetGoBy By) : ICommand;

/// <summary>Who presses: the owner may let anybody of the staff go, a manager the receptionists.</summary>
public sealed record LetGoBy(Guid UserId, bool IsOwner);
