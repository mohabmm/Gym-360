using GymApp.Common.Application.Messaging;

namespace GymApp.Modules.Identity.Application.Commands.LinkRegisteredTrainer;

/// <summary>
/// A coach who made their own account in the coach app waits for a gym; no gym is told, because the
/// account names none. The desk ties them with what they signed up with.
/// </summary>
/// <param name="Contact">Their phone or their email.</param>
public sealed record LinkRegisteredTrainerCommand(Guid GymId, string Contact) : ICommand<RegisteredTrainer>;

public sealed record RegisteredTrainer(Guid UserId, string FirstName, string LastName);
