using GymApp.Common.Application.Messaging;

namespace GymApp.Modules.Training.Application.Queries.IsCoachOfClient;

/// <summary>True when the client has an active package (free sessions included) with this coach at this gym.</summary>
public sealed record IsCoachOfClientQuery(Guid TrainerId, Guid GymId, Guid ClientId) : IQuery<bool>;
