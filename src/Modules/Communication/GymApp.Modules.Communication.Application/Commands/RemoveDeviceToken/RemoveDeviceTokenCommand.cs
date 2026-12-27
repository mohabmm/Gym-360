using GymApp.Common.Application.Messaging;

namespace GymApp.Modules.Communication.Application.Commands.RemoveDeviceToken;

/// <summary>The person signed out on this phone: it stops getting their notifications.</summary>
public sealed record RemoveDeviceTokenCommand(Guid UserId, string Token) : ICommand;
