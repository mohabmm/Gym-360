using GymApp.Common.Application.Time;
using GymApp.Modules.Billing.Application.DTOs;

namespace GymApp.Modules.Billing.Application.Queries.Analytics;

/// <summary>The super admin's gym chart: gyms that signed up in each of the last six months.</summary>
internal static class GymGrowth
{
    private const int Months = 6;

    public static List<TimeSeriesPointDto> Build(IReadOnlyCollection<DateTime> signedUpAt, DateTime utcNow) =>
        GymCalendar.LastMonths(Months, utcNow)
            .Select(month => new TimeSeriesPointDto(
                month.FirstDay.ToString("yyyy-MM-dd"), signedUpAt.Count(month.Contains)))
            .ToList();
}
