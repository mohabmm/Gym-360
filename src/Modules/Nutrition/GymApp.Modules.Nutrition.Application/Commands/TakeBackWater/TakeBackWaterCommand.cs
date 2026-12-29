using GymApp.Common.Application.Messaging;

namespace GymApp.Modules.Nutrition.Application.Commands.TakeBackWater;

/// <summary>Takes one glass, added by mistake, out of the member's own day.</summary>
public sealed record TakeBackWaterCommand(Guid UserId, Guid EntryId) : ICommand;
