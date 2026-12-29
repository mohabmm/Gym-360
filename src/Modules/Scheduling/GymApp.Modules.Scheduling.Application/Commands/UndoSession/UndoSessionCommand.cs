using GymApp.Common.Application.Messaging;

namespace GymApp.Modules.Scheduling.Application.Commands.UndoSession;

/// <summary>The coach undoes a session he recorded by mistake, on the day he recorded it.</summary>
public sealed record UndoSessionCommand(Guid SessionId) : ICommand;
