using GymApp.Common.Application.Time;

namespace GymApp.Modules.Billing.Application.Queries.Revenue;

/// <summary>The gym days a revenue figure covers.</summary>
public sealed record RevenuePeriod(DateOnly From, DateOnly To)
{
    /// <summary>
    /// The days asked for. Without them: the last 12 months ending today, so dashboard widgets
    /// that don't specify a range get a sensible one.
    /// </summary>
    public static RevenuePeriod Of(DateOnly? from, DateOnly? to, DateTime utcNow)
    {
        var lastDay = to ?? GymCalendar.LocalDate(utcNow);
        return new RevenuePeriod(from ?? lastDay.AddMonths(-12), lastDay);
    }
}
