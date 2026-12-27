using GymApp.Modules.Gyms.Application.DTOs;
using GymApp.Modules.Gyms.Application.Services;

namespace GymApp.Tests.Application.Gyms;

/// <summary>
/// The owner dashboard's member chart. Its months are the gym's: a member signed up at 00:30 on
/// the 1st used to be drawn in the month before.
/// </summary>
public class MemberGrowthTests
{
    [Fact]
    public void Members_count_in_the_gym_month_they_joined_and_add_up_month_after_month()
    {
        var onTheFirstAtOne = new DateTime(2026, 11, 30, 23, 0, 0, DateTimeKind.Utc);
        var joined = new[]
        {
            new DateTime(2026, 1, 15, 12, 0, 0, DateTimeKind.Utc), // long before the chart starts
            new DateTime(2026, 6, 30, 21, 30, 0, DateTimeKind.Utc), // 1 July, 00:30 (summer time)
            new DateTime(2026, 11, 30, 21, 30, 0, DateTimeKind.Utc), // 30 November, 23:30
            new DateTime(2026, 11, 30, 22, 30, 0, DateTimeKind.Utc), // 1 December, 00:30
        };

        MemberGrowth.Build(joined, onTheFirstAtOne).Should().Equal(
            new MemberGrowthPoint("Jul", Active: 2, New: 1),
            new MemberGrowthPoint("Aug", Active: 2, New: 0),
            new MemberGrowthPoint("Sep", Active: 2, New: 0),
            new MemberGrowthPoint("Oct", Active: 2, New: 0),
            new MemberGrowthPoint("Nov", Active: 3, New: 1),
            new MemberGrowthPoint("Dec", Active: 4, New: 1));
    }
}
