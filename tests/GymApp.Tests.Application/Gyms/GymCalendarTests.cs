using System.Globalization;
using GymApp.Common.Application.Time;

namespace GymApp.Tests.Application.Gyms;

/// <summary>
/// Check-in "today / this week / this month" on the gym dashboard start at the gym's (Cairo)
/// midnight. Starting them at UTC midnight counted check-ins made between local midnight and
/// 02:00 (winter) / 03:00 (summer) as yesterday. The week starts on Saturday, as gyms in Egypt
/// count it: from Sunday, the owner's "this week" lost every Saturday check-in.
/// </summary>
public class GymCalendarTests
{
    [Theory]
    // Winter (UTC+2), Saturday 26 Dec 2026, 00:30 Cairo: UTC still says the 25th, and the week starts today.
    [InlineData("2026-12-25T22:30:00Z", "2026-12-25T22:00:00Z", "2026-12-25T22:00:00Z", "2026-11-30T22:00:00Z")]
    // Same gym day, late evening.
    [InlineData("2026-12-26T20:00:00Z", "2026-12-25T22:00:00Z", "2026-12-25T22:00:00Z", "2026-11-30T22:00:00Z")]
    // Summer (UTC+3), Wednesday 1 Jul 2026, 01:00 Cairo: UTC still says June.
    [InlineData("2026-06-30T22:00:00Z", "2026-06-30T21:00:00Z", "2026-06-26T21:00:00Z", "2026-06-30T21:00:00Z")]
    // Sunday: the gym's week started yesterday, on Saturday.
    [InlineData("2026-12-20T10:00:00Z", "2026-12-19T22:00:00Z", "2026-12-18T22:00:00Z", "2026-11-30T22:00:00Z")]
    // Friday closes the week that Saturday the 19th opened.
    [InlineData("2026-12-25T10:00:00Z", "2026-12-24T22:00:00Z", "2026-12-18T22:00:00Z", "2026-11-30T22:00:00Z")]
    public void CheckInWindowsAt_StartAtTheGymsLocalMidnight(
        string nowUtc, string todayStartUtc, string weekStartUtc, string monthStartUtc)
    {
        var windows = GymCalendar.CheckInWindowsAt(Utc(nowUtc));

        windows.Should().Be(new CheckInWindows(Utc(todayStartUtc), Utc(weekStartUtc), Utc(monthStartUtc)));
    }

    // Summer time starts at midnight on the last Friday of April: 00:00 does not exist that
    // night, the day starts at 01:00 (+03) and converting "00:00" must not throw.
    [Fact]
    public void StartOfDayUtc_OnTheNightSummerTimeStarts_IsTheFirstMinuteOfThatDay()
    {
        var start = GymCalendar.StartOfDayUtc(new DateOnly(2026, 4, 24));

        start.Should().Be(Utc("2026-04-23T22:00:00Z"));
        GymCalendar.LocalDate(start).Should().Be(new DateOnly(2026, 4, 24));
        GymCalendar.LocalDate(start.AddMinutes(-1)).Should().Be(new DateOnly(2026, 4, 23));
    }

    // A day ends just before the next one starts, so every payment belongs to exactly one day.
    [Fact]
    public void EndOfDayUtc_IsTheLastInstantBeforeTheNextGymDay()
    {
        var newYearsEve = new DateOnly(2026, 12, 31);

        GymCalendar.EndOfDayUtc(newYearsEve).Should().Be(Utc("2026-12-31T22:00:00Z").AddTicks(-1));
        GymCalendar.LocalDate(GymCalendar.EndOfDayUtc(newYearsEve)).Should().Be(newYearsEve);
    }

    // "From the beginning" / "to the end of time" are asked for with the first and last date there is.
    [Fact]
    public void TheFirstAndLastDatesThereAre_DoNotThrow()
    {
        GymCalendar.StartOfDayUtc(DateOnly.MinValue).Year.Should().Be(1);
        GymCalendar.EndOfDayUtc(DateOnly.MaxValue).Year.Should().Be(9999);
    }

    [Fact]
    public void LastMonths_AreGymMonthsAcrossTheYearEnd()
    {
        // 1 January 2027, 00:30 in Cairo.
        var months = GymCalendar.LastMonths(2, Utc("2026-12-31T22:30:00Z"));

        months.Should().Equal(
            new GymMonth(new DateOnly(2026, 12, 1), Utc("2026-11-30T22:00:00Z"), Utc("2026-12-31T22:00:00Z")),
            new GymMonth(new DateOnly(2027, 1, 1), Utc("2026-12-31T22:00:00Z"), Utc("2027-01-31T22:00:00Z")));
    }

    private static DateTime Utc(string instant) => DateTime.Parse(
        instant, CultureInfo.InvariantCulture, DateTimeStyles.AssumeUniversal | DateTimeStyles.AdjustToUniversal);
}
