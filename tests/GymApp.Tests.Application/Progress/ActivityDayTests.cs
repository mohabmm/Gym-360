using GymApp.Common.Domain;
using GymApp.Modules.Gyms.IntegrationEvents;
using GymApp.Modules.Progress.Application.Abstractions;
using GymApp.Modules.Progress.Application.Commands.UpdateStreak;
using GymApp.Modules.Progress.Application.IntegrationEventHandlers;
using GymApp.Modules.Progress.Domain.Entities;
using GymApp.Modules.Progress.Domain.Enums;
using GymApp.Modules.Progress.Domain.Repositories;
using MediatR;

namespace GymApp.Tests.Application.Progress;

/// <summary>Which day a visit counts for, and that the streak is stored.</summary>
public sealed class ActivityDayTests
{
    private static readonly Guid Member = Guid.NewGuid();
    private static readonly Guid Gym = Guid.NewGuid();

    // 00:30 on 1 January in Cairo is still 31 December in UTC: the visit used to count for the day
    // before, so a member who trains after midnight lost his streak.
    [Theory]
    [InlineData("2026-12-31T22:30:00Z", "2027-01-01")]
    [InlineData("2026-12-31T21:59:00Z", "2026-12-31")]
    [InlineData("2026-07-14T21:00:00Z", "2026-07-15")] // summer time
    [InlineData("2026-07-14T10:00:00Z", "2026-07-14")]
    public async Task A_check_in_counts_for_the_day_on_the_gyms_wall(string instant, string day)
    {
        var sender = Substitute.For<ISender>();

        await new CheckInRecordedIntegrationEventHandler(sender).Handle(
            new CheckInRecordedIntegrationEvent(Gym, Member, DateTimeOffset.Parse(instant).UtcDateTime), default);

        await sender.Received(1).Send(
            new UpdateStreakCommand(Member, Gym, "DailyCheckIn", DateOnly.Parse(day)), Arg.Any<CancellationToken>());
    }

    private static Task<Result> Record(IStreakRepository streaks, IProgressUnitOfWork unitOfWork, string type, int day) =>
        new UpdateStreakCommandHandler(streaks, unitOfWork)
            .Handle(new UpdateStreakCommand(Member, Gym, type, new DateOnly(2026, 12, day)), default);

    [Fact]
    public async Task The_first_visit_starts_a_streak_and_the_next_day_grows_the_same_one()
    {
        var streaks = Substitute.For<IStreakRepository>();
        var unitOfWork = Substitute.For<IProgressUnitOfWork>();
        Streak? saved = null;
        await streaks.AddAsync(Arg.Do<Streak>(s => saved = s), Arg.Any<CancellationToken>());

        await Record(streaks, unitOfWork, "DailyCheckIn", 1);
        streaks.GetByUserAndTypeAsync(Member, Gym, StreakType.DailyCheckIn, Arg.Any<CancellationToken>()).Returns(saved);
        await Record(streaks, unitOfWork, "DailyCheckIn", 2);

        saved!.CurrentStreak.Should().Be(2);
        await streaks.ReceivedWithAnyArgs(1).AddAsync(default!, default);
        streaks.Received(1).Update(saved);
        await unitOfWork.Received(2).SaveChangesAsync(Arg.Any<CancellationToken>());
        (await Record(streaks, unitOfWork, "Hourly", 3)).IsFailure.Should().BeTrue();
    }
}
