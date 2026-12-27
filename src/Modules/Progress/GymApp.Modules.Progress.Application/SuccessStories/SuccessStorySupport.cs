using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Domain;
using GymApp.Modules.Progress.Domain.Entities;
using GymApp.Modules.Progress.Domain.Enums;
using GymApp.Modules.Progress.Domain.Repositories;
using GymApp.Modules.Progress.Domain.ValueObjects;

namespace GymApp.Modules.Progress.Application.SuccessStories;

internal static class SuccessStoryGate
{
    /// <summary>Error.None when pt.success_stories is on for the gym.</summary>
    public static async Task<Error> CheckAsync(IFeatureFlagService flags, Guid gymId, CancellationToken cancellationToken) =>
        await flags.IsEnabledAsync(gymId, FeatureKeys.PtSuccessStories, cancellationToken)
            ? Error.None
            : FeatureFlagErrors.FeatureDisabled(FeatureKeys.PtSuccessStories);
}

internal static class SuccessStoryMapper
{
    public static SuccessStoryDto ToDto(SuccessStory story, Guid? viewerCoachId = null) => new(
        story.Id,
        story.Status.ToString(),
        story.Goal?.ToString(),
        story.Weeks,
        story.WeightChangeKg,
        story.DisplayName,
        viewerCoachId is not null && story.TrainerId == viewerCoachId,
        $"api/v1/progress/stories/{story.Id}/before",
        $"api/v1/progress/stories/{story.Id}/after",
        story.CreatedAt);
}

/// <summary>Pure helpers behind the story's name and weight change.</summary>
internal static class StoryFacts
{
    public const int NearbyDays = 14;

    /// <summary>"First name + initial" ("Mohamed A."); null when the name is unknown.</summary>
    public static string? ShortName(string? fullName)
    {
        var parts = (fullName ?? string.Empty).Split(' ', StringSplitOptions.RemoveEmptyEntries);
        return parts.Length switch
        {
            0 => null,
            1 => parts[0],
            _ => $"{parts[0]} {parts[^1][0]}.",
        };
    }

    /// <summary>End minus start weight in kg (1 decimal); null without two different weigh-ins.</summary>
    public static decimal? Change(BodyMetricEntry? start, BodyMetricEntry? end)
    {
        if (start is null || end is null)
            return null;
        if (start.Id == end.Id)
            return null;
        return Math.Round(end.WeightUnit.ToKg(end.Weight)!.Value - start.WeightUnit.ToKg(start.Weight)!.Value, 1);
    }

    /// <summary>
    /// How far from a photo a weigh-in still tells its weight: two weeks, less for photos close
    /// together, so that the two never share a weigh-in or measure a longer time than the photos show.
    /// </summary>
    public static int ReachBetween(DateOnly before, DateOnly after) =>
        Math.Clamp((after.DayNumber - before.DayNumber) / 2, 0, NearbyDays);

    /// <summary>The entry closest to <paramref name="date"/>, if one is within <paramref name="reach"/> days.</summary>
    public static BodyMetricEntry? Nearest(IEnumerable<BodyMetricEntry> entries, DateOnly date, int reach) =>
        entries
            .Where(e => Math.Abs(e.Date.DayNumber - date.DayNumber) <= reach)
            .MinBy(e => Math.Abs(e.Date.DayNumber - date.DayNumber));
}
