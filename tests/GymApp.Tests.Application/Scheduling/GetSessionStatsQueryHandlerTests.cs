using GymApp.Modules.Scheduling.Application.Queries.GetSessionStats;
using GymApp.Modules.Scheduling.Domain.Enums;
using GymApp.Modules.Scheduling.Domain.Repositories;
using GymApp.Modules.Scheduling.Domain.ValueObjects;

namespace GymApp.Tests.Application.Scheduling;

/// <summary>
/// GET /scheduling/sessions/stats: a session the desk reversed after a dispute keeps the Completed
/// status but did not happen, so it is not a completed session.
/// </summary>
public class GetSessionStatsQueryHandlerTests
{
    private static readonly Guid Gym = Guid.NewGuid();
    private static readonly Guid Coach = Guid.NewGuid();

    private readonly ISessionRepository _sessions = Substitute.For<ISessionRepository>();

    private void Counts(SessionStatus status, int count) =>
        _sessions.GetCountByStatusAsync(Coach, status, Arg.Any<GymDateRange>(), Arg.Any<CancellationToken>()).Returns(count);

    [Theory]
    [InlineData(0, 10, 12, 83.33)]
    [InlineData(2, 8, 10, 80)]
    public async Task Reversed_sessions_are_left_out_of_completed_total_and_rate(
        int reversed, int expectedCompleted, int expectedTotal, double expectedRate)
    {
        Counts(SessionStatus.Completed, 10);
        Counts(SessionStatus.NoShow, 1);
        Counts(SessionStatus.CancelledByMember, 1);
        _sessions.GetReversedCountAsync(Coach, Arg.Any<GymDateRange>(), Arg.Any<CancellationToken>()).Returns(reversed);

        var result = await new GetSessionStatsQueryHandler(_sessions)
            .Handle(new GetSessionStatsQuery(Coach, Gym, null, null), CancellationToken.None);

        result.Value.CompletedCount.Should().Be(expectedCompleted);
        result.Value.TotalScheduled.Should().Be(expectedTotal);
        result.Value.CompletionRate.Should().Be(expectedRate);
    }
}
