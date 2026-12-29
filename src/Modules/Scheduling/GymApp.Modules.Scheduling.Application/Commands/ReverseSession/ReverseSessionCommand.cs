using GymApp.Common.Application.Messaging;

namespace GymApp.Modules.Scheduling.Application.Commands.ReverseSession;

/// <summary>
/// The desk takes a session back: it stops counting and the package session is given back. A session
/// the trainee disputed needs no reason; any other recorded session needs a written one.
/// </summary>
public sealed record ReverseSessionCommand(Guid SessionId, Guid GymId, string? Reason = null, Guid? StaffId = null) : ICommand;
