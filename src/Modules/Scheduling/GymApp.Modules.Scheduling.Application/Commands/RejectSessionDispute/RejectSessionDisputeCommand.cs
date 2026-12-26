using GymApp.Common.Application.Messaging;

namespace GymApp.Modules.Scheduling.Application.Commands.RejectSessionDispute;

/// <summary>
/// Desk checked a trainee's dispute and the session did happen: it counts as confirmed, the
/// package session stays deducted and the session leaves the review list.
/// </summary>
public sealed record RejectSessionDisputeCommand(Guid SessionId, Guid GymId) : ICommand;
