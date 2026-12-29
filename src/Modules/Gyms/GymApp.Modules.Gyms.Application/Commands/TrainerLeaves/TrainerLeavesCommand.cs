using GymApp.Common.Application.Messaging;
using GymApp.Modules.Billing.Shared;

namespace GymApp.Modules.Gyms.Application.Commands.TrainerLeaves;

/// <summary>A coach no longer works at the gym («ساب الجيم»), and who goes on with the clients.</summary>
public sealed record TrainerLeavesCommand(Guid GymId, Guid TrainerId, ClientsGoTo Clients) : ICommand;

/// <summary>Who takes the clients of a coach who leaves.</summary>
public sealed record ClientsGoTo
{
    /// <summary>One coach for everybody not named in <see cref="Named"/>.</summary>
    public Guid? Everybody { get; init; }

    /// <summary>A coach of their own for some of them.</summary>
    public IReadOnlyList<ClientMove> Named { get; init; } = [];

    /// <summary>
    /// Some may stay without a coach for now: the gym has nobody else yet. Their sessions are kept,
    /// and are handed over later or with their next package.
    /// </summary>
    public bool MayWait { get; init; }
}
