using GymApp.Common.Application.Abstractions;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Scheduling.Application.Abstractions;
using GymApp.Modules.Scheduling.Application.Commands.QuickLogSession;
using GymApp.Modules.Scheduling.Application.Contracts;
using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.Errors;
using GymApp.Modules.Scheduling.Domain.Repositories;
using GymApp.Modules.Scheduling.Domain.ValueObjects;
using GymApp.Modules.Scheduling.IntegrationEvents;

namespace GymApp.Tests.Application.Pt;

public class QuickLogSessionTests
{
    private readonly ISessionRepository _sessions = Substitute.For<ISessionRepository>();
    private readonly ISessionPackageService _packages = Substitute.For<ISessionPackageService>();
    private readonly IFeatureFlagService _flags = Substitute.For<IFeatureFlagService>();
    private readonly IDateTimeProvider _clock = Substitute.For<IDateTimeProvider>();
    private readonly IIntegrationEventPublisher _events = Substitute.For<IIntegrationEventPublisher>();
    private readonly ISchedulingUnitOfWork _uow = Substitute.For<ISchedulingUnitOfWork>();
    private readonly QuickLogSessionCommandHandler _sut;

    private static readonly Guid Gym = Guid.NewGuid();
    private static readonly Guid Coach = Guid.NewGuid();
    private static readonly Guid Client = Guid.NewGuid();
    private readonly QuickLogSessionCommand _command = new(Gym, Coach, Client, null);

    public QuickLogSessionTests()
    {
        _clock.UtcNow.Returns(new DateTime(2026, 11, 12, 16, 0, 0, DateTimeKind.Utc));
        _flags.IsEnabledAsync(Gym, FeatureKeys.PtDualSessionLogging, Arg.Any<CancellationToken>()).Returns(true);
        _sut = new QuickLogSessionCommandHandler(new QuickLogStateLoader(_sessions, _packages, _clock), _sessions, _flags, _events, _uow);
    }

    [Fact]
    public async Task One_tap_logs_a_completed_session_and_publishes_completion()
    {
        _packages.GetRemainingWithTrainerAsync(new SessionParticipants(Gym, Coach, Client), Arg.Any<CancellationToken>()).Returns(5);

        var result = await _sut.Handle(_command, CancellationToken.None);

        result.IsSuccess.Should().BeTrue();
        result.Value.RemainingSessions.Should().Be(4);
        result.Value.AlreadyLogged.Should().BeFalse();
        await _sessions.Received(1).AddAsync(Arg.Is<Session>(s => s.IsQuickLog), Arg.Any<CancellationToken>());
        _events.Received(1).EnqueueOnce(Arg.Is<SessionCompletedIntegrationEvent>(e => e.MemberId == Client && e.TrainerId == Coach), Arg.Any<Guid>());
        await _uow.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    // A session of the 31st written down on the 2nd is the old month's pay, not the new one's.
    [Fact]
    public async Task A_forgotten_session_is_counted_on_the_day_it_was_trained()
    {
        var lastWeek = new DateOnly(2026, 11, 9);
        _packages.GetRemainingWithTrainerAsync(new SessionParticipants(Gym, Coach, Client), Arg.Any<CancellationToken>()).Returns(5);

        await _sut.Handle(_command with { Date = lastWeek, StartTime = new TimeOnly(18, 0) }, CancellationToken.None);

        _events.Received(1).EnqueueOnce(Arg.Is<SessionCompletedIntegrationEvent>(e => e.TrainedOn == lastWeek), Arg.Any<Guid>());
    }

    [Theory]
    [InlineData("  Knee felt fine ", "Knee felt fine")]
    [InlineData("   ", null)]
    public async Task The_coachs_note_is_kept_without_stray_spaces(string typed, string? kept)
    {
        _packages.GetRemainingWithTrainerAsync(new SessionParticipants(Gym, Coach, Client), Arg.Any<CancellationToken>()).Returns(5);

        await _sut.Handle(_command with { Notes = typed }, CancellationToken.None);

        await _sessions.Received(1).AddAsync(Arg.Is<Session>(s => s.Focus == kept), Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Repeat_tap_within_five_minutes_returns_the_same_session()
    {
        var existing = Session.LogCompleted(
            new SessionParticipants(Gym, Coach, Client), new SessionSchedule(new DateOnly(2026, 11, 12), new TimeOnly(18, 0), 60), null);
        _packages.GetRemainingWithTrainerAsync(new SessionParticipants(Gym, Coach, Client), Arg.Any<CancellationToken>()).Returns(4);
        _sessions.FindRecentQuickLogAsync(Coach, Client, Arg.Any<DateTime>(), Arg.Any<CancellationToken>()).Returns(existing);

        var result = await _sut.Handle(_command, CancellationToken.None);

        result.Value.SessionId.Should().Be(existing.Id);
        result.Value.AlreadyLogged.Should().BeTrue();
        result.Value.RemainingSessions.Should().Be(4, "the balance the first tap left, not one less");
        await _sessions.DidNotReceiveWithAnyArgs().AddAsync(default!, default);
        await _uow.DidNotReceiveWithAnyArgs().SaveChangesAsync(default);
    }

    // The coach app always sends a start time. The first request was saved at 18:00 but the phone
    // timed out; the retry carries a neighbouring quarter hour. It used to log (and deduct) a second
    // session. A start further away, or another day, is a real second session: a coach catching up
    // in the evening logs the client's 10:00 and 18:00 back to back, which the guard used to swallow.
    [Theory]
    [InlineData(0, "17:45", true)]
    [InlineData(0, "18:15", true)]
    [InlineData(0, "17:44", false)]
    [InlineData(0, "10:00", false)]
    [InlineData(-1, "17:45", false)]
    public async Task Logged_again_moments_later_it_is_the_same_session_only_when_it_starts_within_a_quarter_hour(
        int dayOffset, string start, bool alreadyLogged)
    {
        var today = new DateOnly(2026, 11, 12);
        var existing = Session.LogCompleted(
            new SessionParticipants(Gym, Coach, Client), new SessionSchedule(today, new TimeOnly(18, 0), 60), null);
        _packages.GetRemainingWithTrainerAsync(new SessionParticipants(Gym, Coach, Client), Arg.Any<CancellationToken>()).Returns(4);
        _sessions.FindRecentQuickLogAsync(Coach, Client, Arg.Any<DateTime>(), Arg.Any<CancellationToken>()).Returns(existing);
        var again = _command with { Date = today.AddDays(dayOffset), StartTime = TimeOnly.Parse(start) };

        var result = await _sut.Handle(again, CancellationToken.None);

        result.Value.AlreadyLogged.Should().Be(alreadyLogged);
        (result.Value.SessionId == existing.Id).Should().Be(alreadyLogged);
        await _sessions.ReceivedWithAnyArgs(alreadyLogged ? 0 : 1).AddAsync(default!, default);
    }

    // The night's last session: saved as Thursday 23:45, the phone timed out, and the retry a minute
    // later carries Friday 00:00. It is the same session; it used to take a second one off the package.
    [Fact]
    public async Task A_retry_that_crosses_midnight_is_still_the_same_session()
    {
        _clock.UtcNow.Returns(new DateTime(2026, 11, 12, 22, 1, 0, DateTimeKind.Utc));
        var existing = Session.LogCompleted(
            new SessionParticipants(Gym, Coach, Client), new SessionSchedule(new DateOnly(2026, 11, 12), new TimeOnly(23, 45), 60), null);
        _packages.GetRemainingWithTrainerAsync(new SessionParticipants(Gym, Coach, Client), Arg.Any<CancellationToken>()).Returns(4);
        _sessions.FindRecentQuickLogAsync(Coach, Client, Arg.Any<DateTime>(), Arg.Any<CancellationToken>()).Returns(existing);

        var result = await _sut.Handle(
            _command with { Date = new DateOnly(2026, 11, 13), StartTime = new TimeOnly(0, 0) }, CancellationToken.None);

        result.Value.SessionId.Should().Be(existing.Id);
        result.Value.AlreadyLogged.Should().BeTrue();
        await _sessions.DidNotReceiveWithAnyArgs().AddAsync(default!, default);
    }

    [Fact]
    public async Task The_retry_guard_looks_back_five_minutes_from_now()
    {
        _packages.GetRemainingWithTrainerAsync(new SessionParticipants(Gym, Coach, Client), Arg.Any<CancellationToken>()).Returns(4);

        await _sut.Handle(_command with { StartTime = new TimeOnly(17, 45) }, CancellationToken.None);

        await _sessions.Received(1).FindRecentQuickLogAsync(
            Coach, Client, new DateTime(2026, 11, 12, 15, 55, 0, DateTimeKind.Utc), Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Client_without_a_package_with_this_coach_is_rejected()
    {
        _packages.GetRemainingWithTrainerAsync(new SessionParticipants(Gym, Coach, Client), Arg.Any<CancellationToken>()).Returns((int?)null);

        var result = await _sut.Handle(_command, CancellationToken.None);

        result.Error.Should().Be(SchedulingErrors.ClientNotAssignedToTrainer);
    }

    [Fact]
    public async Task Package_with_no_sessions_left_is_rejected()
    {
        _packages.GetRemainingWithTrainerAsync(new SessionParticipants(Gym, Coach, Client), Arg.Any<CancellationToken>()).Returns(0);

        var result = await _sut.Handle(_command, CancellationToken.None);

        result.Error.Should().Be(SchedulingErrors.NoSessionsRemaining);
    }

    [Fact]
    public void The_request_must_say_which_gym_coach_and_client_and_keep_notes_short()
    {
        var validator = new QuickLogSessionCommandValidator();
        var day = new QuickLogPlanDay(Guid.NewGuid(), "day-1");

        string[] Broken(QuickLogSessionCommand c) => validator.Validate(c).Errors.Select(e => e.PropertyName).Distinct().ToArray();

        Broken(_command with { Notes = new string('x', 500), PlanDay = day }).Should().BeEmpty();
        Broken(_command with { GymId = Guid.Empty }).Should().Equal("GymId");
        Broken(_command with { TrainerId = Guid.Empty }).Should().Equal("TrainerId");
        Broken(_command with { MemberId = Guid.Empty }).Should().Equal("MemberId");
        Broken(_command with { Notes = new string('x', 501) }).Should().Equal("Notes");
        Broken(_command with { PlanDay = day with { PlanId = Guid.Empty } }).Should().Equal("PlanDay.PlanId");
        Broken(_command with { PlanDay = day with { DayKey = "" } }).Should().Equal("PlanDay.DayKey");
        Broken(_command with { PlanDay = day with { DayKey = new string('x', 51) } }).Should().Equal("PlanDay.DayKey");
    }

    [Fact]
    public async Task Blocked_when_dual_session_logging_is_off()
    {
        _flags.IsEnabledAsync(Gym, FeatureKeys.PtDualSessionLogging, Arg.Any<CancellationToken>()).Returns(false);

        var result = await _sut.Handle(_command, CancellationToken.None);

        result.Error.Code.Should().Be("FEATURE_DISABLED:pt.dual_session_logging");
    }
}
