using GymApp.Common.Application.Messaging;

namespace GymApp.Modules.Billing.Application.Queries.FinishedPackages;

/// <summary>Members of the gym whose last paid package is used up and who have no sessions left: who to call about renewing.</summary>
public sealed record GetFinishedPackagesQuery(Guid GymId) : IQuery<IReadOnlyList<FinishedPackageDto>>;

public sealed record FinishedPackageDto
{
    public required Guid PackageId { get; init; }
    public required Guid MemberId { get; init; }
    public required string MemberName { get; init; }
    public string? MemberPhone { get; init; }
    public required Guid TrainerId { get; init; }
    public required string TrainerName { get; init; }
    public required string PackageName { get; init; }
    public required int TotalSessions { get; init; }
    public required DateTime FinishedAt { get; init; }
    public required int DaysSinceFinished { get; init; }
}
