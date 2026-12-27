using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.Errors;

namespace GymApp.Tests.Domain.Scheduling;

/// <summary>The hours a coach works each week and the days he is away.</summary>
public sealed class TrainerAvailabilityTests
{
    private static readonly DateOnly Holiday = new(2027, 1, 7);

    private static TrainerAvailability SundayFrom(string from, string to)
    {
        var hours = TrainerAvailability.Create(Guid.NewGuid(), Guid.NewGuid());
        hours.AddSlot(DayOfWeek.Sunday, TimeOnly.Parse(from), TimeOnly.Parse(to));
        return hours;
    }

    // One-hour sessions inside 09:00 to 12:00: the last one starts at 11:00.
    [Theory]
    [InlineData(DayOfWeek.Sunday, "09:00", true)]
    [InlineData(DayOfWeek.Sunday, "11:00", true)]
    [InlineData(DayOfWeek.Sunday, "11:01", false)]
    [InlineData(DayOfWeek.Sunday, "08:59", false)]
    [InlineData(DayOfWeek.Monday, "10:00", false)]
    public void A_session_must_fit_inside_the_hours_of_that_day(DayOfWeek day, string time, bool fits) =>
        SundayFrom("09:00", "12:00").HasAvailableSlot(day, TimeOnly.Parse(time)).Should().Be(fits);

    // Mornings and evenings are two windows: a time has to fit one of them, not both.
    [Theory]
    [InlineData("09:00", true)]
    [InlineData("18:00", true)]
    [InlineData("14:00", false)]
    public void A_coach_with_a_midday_break_is_free_on_both_sides_of_it(string time, bool fits)
    {
        var hours = SundayFrom("09:00", "12:00");
        hours.AddSlot(DayOfWeek.Sunday, new TimeOnly(17, 0), new TimeOnly(21, 0));

        hours.HasAvailableSlot(DayOfWeek.Sunday, TimeOnly.Parse(time)).Should().Be(fits);
    }

    [Fact]
    public void Nobody_books_past_midnight_after_the_coach_went_home() =>
        SundayFrom("18:00", "23:59").HasAvailableSlot(DayOfWeek.Sunday, new TimeOnly(23, 30)).Should().BeFalse();

    [Theory]
    [InlineData(DayOfWeek.Sunday, "11:59", "13:00", true)]
    [InlineData(DayOfWeek.Sunday, "08:00", "09:01", true)]
    [InlineData(DayOfWeek.Sunday, "12:00", "13:00", false)]
    [InlineData(DayOfWeek.Sunday, "08:00", "09:00", false)]
    [InlineData(DayOfWeek.Monday, "09:00", "12:00", false)]
    public void Two_windows_on_one_day_may_touch_but_not_overlap(DayOfWeek day, string from, string to, bool overlaps)
    {
        var hours = SundayFrom("09:00", "12:00");

        var added = hours.AddSlot(day, TimeOnly.Parse(from), TimeOnly.Parse(to));

        added.IsFailure.Should().Be(overlaps);
        hours.WeeklySlots.Should().HaveCount(overlaps ? 1 : 2);
    }

    [Fact]
    public void A_day_off_is_blocked_once_and_only_a_blocked_day_can_be_opened()
    {
        var hours = SundayFrom("09:00", "12:00");

        hours.BlockDate(Holiday, "Eid").IsSuccess.Should().BeTrue();
        hours.BlockDate(Holiday, "Eid again").Error.Should().Be(SchedulingErrors.DateAlreadyBlocked);
        hours.IsDateBlocked(Holiday).Should().BeTrue();
        hours.IsDateBlocked(Holiday.AddDays(1)).Should().BeFalse();

        hours.UnblockDate(Holiday.AddDays(1)).IsFailure.Should().BeTrue();
        hours.UnblockDate(Holiday).IsSuccess.Should().BeTrue();
        hours.IsDateBlocked(Holiday).Should().BeFalse();
    }
}
