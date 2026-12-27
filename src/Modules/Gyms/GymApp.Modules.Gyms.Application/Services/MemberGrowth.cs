using GymApp.Common.Application.Time;
using GymApp.Modules.Gyms.Application.DTOs;

namespace GymApp.Modules.Gyms.Application.Services;

/// <summary>The owner dashboard's member chart: one point per month for the last six months.</summary>
internal static class MemberGrowth
{
    private const int Months = 6;

    private static readonly string[] MonthLabels =
        { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" };

    /// <summary>For each month: who joined in it, and how many had joined by its end.</summary>
    public static List<MemberGrowthPoint> Build(IReadOnlyCollection<DateTime> joinedAt, DateTime utcNow) =>
        GymCalendar.LastMonths(Months, utcNow)
            .Select(month => new MemberGrowthPoint(
                MonthLabels[month.FirstDay.Month - 1],
                Active: joinedAt.Count(joined => joined < month.EndUtc),
                New: joinedAt.Count(month.Contains)))
            .ToList();
}
