using GymApp.Common.Application.Abstractions;
using GymApp.Common.Application.Backup;

namespace GymApp.Tests.Application.Common;

/// <summary>One copy of the data a day at 03:30 in Cairo, seven kept, and a missed one is never quiet.</summary>
public sealed class DailyBackupTests
{
    private static DateTime Utc(string value) => DateTime.SpecifyKind(DateTime.Parse(value), DateTimeKind.Utc);

    [Theory]
    [InlineData("2027-01-09 01:29:59", "2027-01-08 01:30:00")] // one second early: still yesterday's copy
    [InlineData("2027-01-09 01:30:00", "2027-01-09 01:30:00")]
    [InlineData("2027-01-09 22:30:00", "2027-01-09 01:30:00")] // already the 10th in Cairo, before 03:30
    [InlineData("2027-07-09 00:30:00", "2027-07-09 00:30:00")] // summer time: 03:30 is an hour earlier in UTC
    public void The_copy_is_due_at_half_past_three_in_cairo(string now, string due) =>
        DailyBackup.LatestDueUtc(Utc(now)).Should().Be(Utc(due));

    [Fact]
    public void Seven_days_have_seven_files_and_the_eighth_day_reuses_the_first()
    {
        var names = Enumerable.Range(0, 8).Select(day => DailyBackup.FileName(Utc("2027-01-09 01:30").AddDays(day))).ToList();

        names.Take(7).Should().OnlyHaveUniqueItems();
        names[7].Should().Be(names[0]);
        names[0].Should().Be("daily-saturday.bak");
    }

    [Fact]
    public void The_file_is_named_after_the_day_in_cairo_not_in_utc() =>
        DailyBackup.FileName(Utc("2027-01-08 23:00")).Should().Be("daily-saturday.bak");

    [Theory]
    [InlineData(null, "2027-01-09 12:00", BackupState.Late)] // never taken
    [InlineData("2027-01-09 01:30", "2027-01-09 12:00", BackupState.Ok)]
    [InlineData("2027-01-08 01:30", "2027-01-09 03:29", BackupState.Ok)] // today's may still be running
    [InlineData("2027-01-08 01:30", "2027-01-09 03:30", BackupState.Late)] // two hours past and no copy
    public void A_missing_copy_shows_as_late_two_hours_after_its_time(string? last, string now, BackupState expected) =>
        DailyBackup.StateAt(last is null ? null : Utc(last), Utc(now)).Should().Be(expected);

    private sealed class Clock(DateTime now) : IDateTimeProvider
    {
        public DateTime UtcNow => now;
    }

    private static async Task<IDatabaseBackup> RunAsync(DateTime? last, string now)
    {
        var backup = Substitute.For<IDatabaseBackup>();
        backup.LastGoodCopyUtcAsync(default).ReturnsForAnyArgs(last);
        await new DailyBackupRunner(backup, new Clock(Utc(now))).RunIfDueAsync(default);
        return backup;
    }

    [Fact]
    public async Task A_day_without_a_copy_gets_one_even_when_the_server_was_off_at_half_past_three()
    {
        var backup = await RunAsync(Utc("2027-01-08 01:30"), "2027-01-09 09:00");

        await backup.Received(1).TakeAsync("daily-saturday.bak", Utc("2027-01-09 09:00"), Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task A_day_that_has_its_copy_does_not_get_a_second_one()
    {
        var backup = await RunAsync(Utc("2027-01-09 01:30"), "2027-01-09 02:00");

        await backup.DidNotReceiveWithAnyArgs().TakeAsync(default!, default, default);
    }

    [Fact]
    public async Task The_first_run_on_a_new_server_takes_a_copy()
    {
        var backup = await RunAsync(null, "2026-12-27 18:00");

        await backup.ReceivedWithAnyArgs(1).TakeAsync(default!, default, default);
    }
}
