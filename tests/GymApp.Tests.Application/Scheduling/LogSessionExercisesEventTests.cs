using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Scheduling.Application.Abstractions;
using GymApp.Modules.Scheduling.Application.Commands.LogSessionExercises;
using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.Repositories;
using GymApp.Modules.Scheduling.Domain.ValueObjects;
using GymApp.Modules.Scheduling.IntegrationEvents;

namespace GymApp.Tests.Application.Scheduling;

/// The member hears "your recap is ready" once: on the coach's first exercise log, not on edits.
public sealed class LogSessionExercisesEventTests
{
    private static readonly Guid Gym = Guid.NewGuid();
    private static readonly Guid Coach = Guid.NewGuid();
    private static readonly Guid Member = Guid.NewGuid();

    private readonly ISessionRepository _sessions = Substitute.For<ISessionRepository>();
    private readonly IIntegrationEventPublisher _events = Substitute.For<IIntegrationEventPublisher>();
    private readonly LogSessionExercisesCommandHandler _sut;

    public LogSessionExercisesEventTests()
    {
        _sut = new LogSessionExercisesCommandHandler(_sessions, Substitute.For<ISchedulingUnitOfWork>(), _events);
    }

    private Session NewSession()
    {
        var session = Session.LogCompleted(
            new SessionParticipants(Gym, Coach, Member),
            new SessionSchedule(new DateOnly(2026, 12, 1), new TimeOnly(18, 0), 60),
            notes: null);
        _sessions.GetByIdAsync(session.Id, Arg.Any<CancellationToken>()).Returns(session);
        return session;
    }

    private static ExerciseLogItem Item(string name, int order) =>
        new(null, name, null, order, 3, "8", 60m, null, null);

    [Fact]
    public async Task First_log_enqueues_the_recap_event_with_the_member_and_count()
    {
        var session = NewSession();

        var result = await _sut.Handle(
            new LogSessionExercisesCommand(session.Id, Coach, new[] { Item("Bench", 0), Item("Row", 1) }, null),
            CancellationToken.None);

        result.IsSuccess.Should().BeTrue();
        _events.Received(1).Enqueue(Arg.Is<IIntegrationEvent>(e =>
            e is SessionExercisesLoggedIntegrationEvent
            && ((SessionExercisesLoggedIntegrationEvent)e).SessionId == session.Id
            && ((SessionExercisesLoggedIntegrationEvent)e).MemberId == Member
            && ((SessionExercisesLoggedIntegrationEvent)e).GymId == Gym
            && ((SessionExercisesLoggedIntegrationEvent)e).TrainerId == Coach
            && ((SessionExercisesLoggedIntegrationEvent)e).ExerciseCount == 2));
    }

    [Fact]
    public async Task Saving_the_session_exercises_again_replaces_them_instead_of_doubling()
    {
        var session = NewSession();
        await _sut.Handle(new LogSessionExercisesCommand(session.Id, Coach, new[] { Item("Bench", 0), Item("Row", 1) }, null), CancellationToken.None);

        await _sut.Handle(new LogSessionExercisesCommand(session.Id, Coach, new[] { Item("Bench", 0), Item("Row", 1) }, null), CancellationToken.None);

        session.ExerciseLogs.Select(l => l.ExerciseName).Should().BeEquivalentTo("Bench", "Row");
    }

    [Fact]
    public async Task Adding_more_exercises_later_does_not_notify_again()
    {
        var session = NewSession();
        await _sut.Handle(new LogSessionExercisesCommand(session.Id, Coach, new[] { Item("Bench", 0) }, null), CancellationToken.None);
        _events.ClearReceivedCalls();

        await _sut.Handle(new LogSessionExercisesCommand(session.Id, Coach, new[] { Item("Row", 1) }, null), CancellationToken.None);

        _events.DidNotReceiveWithAnyArgs().Enqueue(default!);
    }

    [Fact]
    public async Task Wrong_coach_enqueues_nothing()
    {
        var session = NewSession();

        await _sut.Handle(new LogSessionExercisesCommand(session.Id, Guid.NewGuid(), new[] { Item("Bench", 0) }, null), CancellationToken.None);

        _events.DidNotReceiveWithAnyArgs().Enqueue(default!);
    }
}
