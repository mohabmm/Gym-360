using GymApp.Common.Application.Messaging;
using GymApp.Modules.Billing.Application.DTOs;

namespace GymApp.Modules.Billing.Application.Queries.SessionPackages;

public sealed record GetSessionPackagesQuery(
    Guid GymId,
    Guid? TrainerId,
    Guid? MemberId,
    string? Status) : IQuery<List<SessionPackageDto>>
{
    /// <summary>Asked by the desk, which also sees what was paid; a coach does not. See <see cref="DeskPackageView"/>.</summary>
    public bool ForTheDesk { get; init; }

    /// <summary>Only packages with money still to come, finished ones too.</summary>
    public bool OnlyOwed { get; init; }

    /// <summary>Also people the gym removed: what they owe is still owed.</summary>
    public bool WithWhoLeft { get; init; }
}
