using GymApp.Common.Application.Messaging;

namespace GymApp.Modules.Billing.Application.Queries.TrialRecaps;

/// <summary>pt.trial_recap: the plans this coach already sent after a trial, so none is written twice.</summary>
public sealed record GetCoachTrialRecapsQuery(Guid GymId, Guid TrainerId) : IQuery<IReadOnlyList<SentTrialRecapDto>>;

public sealed record SentTrialRecapDto(
    Guid PackageId,
    Guid MemberId,
    string Note,
    int RecommendedSessions,
    DateTime SentAt);
