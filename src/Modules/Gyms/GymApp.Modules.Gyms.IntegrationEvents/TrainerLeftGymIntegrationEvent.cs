using GymApp.Common.Domain;

namespace GymApp.Modules.Gyms.IntegrationEvents;

/// <summary>
/// A coach stopped working at the gym, or somebody who left before had more of their clients handed
/// over. <paramref name="Clients"/> are the members who go on with another coach.
/// </summary>
public sealed record TrainerLeftGymIntegrationEvent(
    Guid GymId,
    Guid TrainerId,
    DateTime LeftAtUtc,
    IReadOnlyList<ClientHandedOver> Clients) : IIntegrationEvent;

public sealed record ClientHandedOver(Guid MemberId, Guid ToTrainerId);
