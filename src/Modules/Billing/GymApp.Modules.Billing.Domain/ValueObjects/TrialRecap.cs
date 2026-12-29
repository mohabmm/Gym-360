using GymApp.Common.Domain;
using GymApp.Modules.Billing.Domain.Errors;

namespace GymApp.Modules.Billing.Domain.ValueObjects;

/// <summary>
/// pt.trial_recap: the coach's short plan for a trainee after the free trial. The coach only
/// recommends a package size; the desk prices it (trainers never set prices).
/// </summary>
public sealed record TrialRecap
{
    public const int MaxNoteLength = 500;
    public const int MinSessions = 1;
    public const int MaxSessions = 1000;

    private TrialRecap(string note, int recommendedSessions, DateTime sentAtUtc)
    {
        Note = note;
        RecommendedSessions = recommendedSessions;
        SentAtUtc = sentAtUtc;
    }

    public string Note { get; }
    public int RecommendedSessions { get; }
    public DateTime SentAtUtc { get; }

    public static Result<TrialRecap> Create(string? note, int recommendedSessions, DateTime sentAtUtc)
    {
        var trimmed = note?.Trim() ?? string.Empty;
        if (trimmed.Length == 0 || trimmed.Length > MaxNoteLength)
            return Result.Failure<TrialRecap>(BillingErrors.TrialRecapInvalidNote);

        if (!IsValidSize(recommendedSessions))
            return Result.Failure<TrialRecap>(BillingErrors.TrialRecapInvalidSessions);

        return Result.Success(new TrialRecap(trimmed, recommendedSessions, sentAtUtc));
    }

    /// <summary>
    /// Any size a gym may sell: the coach suggests from the gym's own packages, and a gym may well sell
    /// 10. Older apps offer fixed sizes, which are within it.
    /// </summary>
    public static bool IsValidSize(int sessions) => sessions is >= MinSessions and <= MaxSessions;
}
