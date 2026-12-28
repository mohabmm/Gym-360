using GymApp.Common.Application.Messaging;
using GymApp.Modules.Billing.Application.DTOs;

namespace GymApp.Modules.Billing.Application.Queries.SessionPackages;

public sealed record GetSessionPackagesQuery(
    Guid GymId,
    Guid? TrainerId,
    Guid? MemberId,
    string? Status) : IQuery<List<SessionPackageDto>>
{
    /// <summary>What was paid of each package's price: for the desk, not for the coach.</summary>
    public bool WithMoney { get; init; }

    /// <summary>Only packages with money still to come, finished ones too.</summary>
    public bool OnlyOwed { get; init; }
}
