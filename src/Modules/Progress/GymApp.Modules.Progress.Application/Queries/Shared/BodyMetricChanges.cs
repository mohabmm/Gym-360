using GymApp.Modules.Progress.Domain.Entities;
using GymApp.Modules.Progress.Domain.Enums;

namespace GymApp.Modules.Progress.Application.Queries.Shared;

/// <summary>
/// Change in weight (kg, whatever unit each was logged in) and body fat between the first and the
/// latest time each was measured: a tape-only entry has neither and is passed over.
/// </summary>
internal sealed record BodyMetricChanges(decimal? WeightChange, decimal? BodyFatChange)
{
    /// <param name="entriesOldestFirst">Entries ordered by date ascending.</param>
    public static BodyMetricChanges Between(IReadOnlyList<BodyMetricEntry> entriesOldestFirst) =>
        new(
            Change(entriesOldestFirst.Select(e => e.WeightUnit.ToKg(e.Weight))),
            Change(entriesOldestFirst.Select(e => e.BodyFatPercentage)));

    /// <summary>Latest minus first, to one decimal; null until it was measured twice.</summary>
    private static decimal? Change(IEnumerable<decimal?> values)
    {
        var measured = values.OfType<decimal>().ToList();
        return measured.Count < 2 ? null : Math.Round(measured[^1] - measured[0], 1, MidpointRounding.AwayFromZero);
    }
}
