using GymApp.Common.Application.Messaging;
using GymApp.Modules.Gyms.Application.DTOs;

namespace GymApp.Modules.Gyms.Application.Queries.GetTrainerWork;

public sealed record GetTrainerWorkQuery(Guid GymId, Guid TrainerId) : IQuery<TrainerWorkDto>;
