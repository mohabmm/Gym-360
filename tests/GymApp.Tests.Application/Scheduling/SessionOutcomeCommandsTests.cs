using GymApp.Common.Application.Abstractions;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Scheduling.Application.Abstractions;
using GymApp.Modules.Scheduling.Application.Commands.CompleteSession;
using GymApp.Modules.Scheduling.Application.Commands.MarkNoShow;
using GymApp.Modules.Scheduling.Application.Commands.RespondToSession;
using GymApp.Modules.Scheduling.Application.Commands.ReverseSession;
using GymApp.Modules.Scheduling.Application.Commands.UndoSession;
using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.Enums;
using GymApp.Modules.Scheduling.Domain.Errors;
using GymApp.Modules.Scheduling.Domain.Repositories;
using GymApp.Modules.Scheduling.Domain.ValueObjects;
using GymApp.Modules.Scheduling.IntegrationEvents;

namespace GymApp.Tests.Application.Scheduling;

/// <summary>
/// The steps that move the member's balance: a finished session takes one off (billing hears it
/// from the event), the member confirms or disputes it, and the desk gives it back.
/// </summary>
public sealed class SessionOutcomeCommandsTests
{
    private static readonly Guid Gym = Guid.NewGuid();
    private static readonly Guid Coach = Guid.NewGuid();
    private static readonly Guid Member = Guid.NewGuid();
    private static readonly DateTime NowUtc = new(2026, 12, 31, 20, 0, 0, DateTimeKind.Utc);

    private readonly ISessionRepository _sessions = Substitute.For<ISessionRepository>();
    private readonly IIntegrationEventPublisher _events = Substitute.For<IIntegrationEventPublisher>();
    private readonly ISchedulingUnitOfWork _unitOfWork = Substitute.For<ISchedulingUnitOfWork>();
    private readonly IDateTimeProvider _clock = Substitute.For<IDateTimeProvider>();

    public SessionOutcomeCommandsTests() => _clock.UtcNow.Returns(NowUtc);

    private Session Stored(Session session)
    {
        _sessions.GetByIdAsync(session.Id, Arg.Any<CancellationToken>()).Returns(session);
        return session;
    }

    private Session Booked() => Stored(Session.Create(
        new SessionParticipants(Gym, Coach, Member),
        new SessionSchedule(new DateOnly(2026, 12, 31), new TimeOnly(20, 0), 60),
        SessionType.PersonalTraining));

    private Session InProgress()
    {
        var session = Booked();
        session.Confirm(DateTime.MinValue);
        session.StartSession(DateTime.MinValue, new EarlyStartPolicy(15, AllowEarlyStart: true));
        return session;
    }

    private Session Logged() => Stored(Session.LogCompleted(
        new SessionParticipants(Gym, Coach, Member),
        new SessionSchedule(new DateOnly(2026, 12, 31), new TimeOnly(20, 0), 60),
        notes: null));

    private Session Disputed()
    {
        var session = Logged();
        session.DisputeByMember(new MemberResponse(Member, NowUtc, "I was not there"));
        return session;
    }

    private Task<Result> Complete(Session s) =>
        new CompleteSessionCommandHandler(_sessions, _unitOfWork, _events).Handle(new CompleteSessionCommand(s.Id), CancellationToken.None);

    private Task<Result> Respond(Session s, Guid by, bool confirmed) =>
        new RespondToSessionCommandHandler(_sessions, _clock, _events, _unitOfWork)
            .Handle(new RespondToSessionCommand(s.Id, by, confirmed, confirmed ? null : "I was not there"), CancellationToken.None);

    private Task<Result> GiveBack(Session s, Guid gym, string? reason = null) =>
        new ReverseSessionCommandHandler(_sessions, _events, _unitOfWork).Handle(new ReverseSessionCommand(s.Id, gym, reason), CancellationToken.None);

    private Task<Result> Undo(Session s) =>
        new UndoSessionCommandHandler(_sessions, _clock, _events, _unitOfWork).Handle(new UndoSessionCommand(s.Id), CancellationToken.None);

    private async Task ShouldBeSaved(Session session)
    {
        _sessions.Received(1).Update(session);
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    private async Task NothingHappened()
    {
        _events.DidNotReceiveWithAnyArgs().Enqueue(default!);
        await _unitOfWork.DidNotReceiveWithAnyArgs().SaveChangesAsync(default);
    }

    [Fact]
    public async Task Finishing_a_session_tells_billing_once_who_trained_whom()
    {
        var session = InProgress();

        (await Complete(session)).IsSuccess.Should().BeTrue();

        session.Status.Should().Be(SessionStatus.Completed);
        _events.Received(1).Enqueue(new SessionCompletedIntegrationEvent(session.Id, Coach, Member, Gym, TrainedOn: session.ScheduledDate));
        await ShouldBeSaved(session);
    }

    [Fact]
    public async Task Finishing_the_same_session_again_takes_nothing_more()
    {
        var session = InProgress();
        await Complete(session);
        _events.ClearReceivedCalls();
        _unitOfWork.ClearReceivedCalls();

        (await Complete(session)).Error.Should().Be(SchedulingErrors.AlreadyCompleted);

        await NothingHappened();
    }

    [Fact]
    public async Task The_member_confirms_and_the_desk_is_not_bothered()
    {
        var session = Logged();

        (await Respond(session, Member, confirmed: true)).IsSuccess.Should().BeTrue();

        session.MemberConfirmation.Should().Be(MemberConfirmationStatus.Confirmed);
        session.MemberRespondedAt.Should().Be(NowUtc);
        _events.DidNotReceiveWithAnyArgs().Enqueue(default!);
        await ShouldBeSaved(session);
    }

    [Fact]
    public async Task The_member_disputes_and_the_desk_hears_about_it_with_the_reason_kept()
    {
        var session = Logged();

        (await Respond(session, Member, confirmed: false)).IsSuccess.Should().BeTrue();

        session.MemberConfirmation.Should().Be(MemberConfirmationStatus.Disputed);
        session.DisputeReason.Should().Be("I was not there");
        _events.Received(1).Enqueue(new SessionDisputedIntegrationEvent(session.Id, Coach, Member, Gym));
        await ShouldBeSaved(session);
    }

    // «ليست لي» sits next to the green button, and pressing it by mistake could not be taken back.
    [Fact]
    public async Task A_member_who_said_no_by_mistake_takes_it_back_until_the_desk_has_answered()
    {
        var session = Disputed();

        (await Respond(session, Member, confirmed: true)).IsSuccess.Should().BeTrue();

        session.MemberConfirmation.Should().Be(MemberConfirmationStatus.Confirmed);
        session.DisputeReason.Should().BeNull();
        _events.Received(1).Enqueue(new SessionDisputeTakenBackIntegrationEvent(session.Id, Coach, Member, Gym));
        (await GiveBack(session, Gym)).IsFailure.Should().BeTrue("nothing is waiting for the desk any more");
        await ShouldBeSaved(session);
    }

    [Fact]
    public async Task What_the_desk_decided_stays_decided()
    {
        var session = Disputed();
        await GiveBack(session, Gym);

        (await Respond(session, Member, confirmed: true)).Error.Should().Be(SchedulingErrors.MemberConfirmationNotPending);

        session.MemberConfirmation.Should().Be(MemberConfirmationStatus.Reversed);
    }

    [Fact]
    public async Task Someone_else_cannot_answer_for_the_member()
    {
        var session = Logged();

        (await Respond(session, Coach, confirmed: true)).Error.Should().Be(SchedulingErrors.NotSessionParticipant);

        session.MemberConfirmation.Should().Be(MemberConfirmationStatus.Pending);
        await NothingHappened();
    }

    [Fact]
    public async Task The_desk_accepts_a_dispute_and_the_session_goes_back_once()
    {
        var session = Disputed();

        (await GiveBack(session, Gym)).IsSuccess.Should().BeTrue();
        (await GiveBack(session, Gym)).Error.Should().Be(SchedulingErrors.SessionNotDisputed);

        session.MemberConfirmation.Should().Be(MemberConfirmationStatus.Reversed);
        _events.Received(1).Enqueue(new SessionReversedIntegrationEvent(session.Id, Coach, Member, Gym));
        await ShouldBeSaved(session);
    }

    [Fact]
    public async Task The_desk_takes_back_a_session_recorded_by_mistake_and_everyone_can_say_which_day_and_why()
    {
        var session = Logged();
        await Respond(session, Member, confirmed: true);
        _unitOfWork.ClearReceivedCalls();
        _sessions.ClearReceivedCalls();

        (await GiveBack(session, Gym, "The wrong client")).IsSuccess.Should().BeTrue();

        _events.Received(1).Enqueue(new SessionReversedIntegrationEvent(session.Id, Coach, Member, Gym,
            new SessionTakenBack(ByCoach: false, new DateOnly(2026, 12, 31), "The wrong client")));
        await ShouldBeSaved(session);
    }

    [Fact]
    public async Task The_coach_undoes_what_he_recorded_today_and_the_session_goes_back()
    {
        _clock.UtcNow.Returns(DateTime.UtcNow);
        var session = Logged();

        (await Undo(session)).IsSuccess.Should().BeTrue();

        _events.Received(1).Enqueue(new SessionReversedIntegrationEvent(session.Id, Coach, Member, Gym,
            new SessionTakenBack(ByCoach: true, new DateOnly(2026, 12, 31), null)));
        await ShouldBeSaved(session);
    }

    [Fact]
    public async Task The_day_after_the_coach_is_sent_to_the_desk()
    {
        _clock.UtcNow.Returns(DateTime.UtcNow.AddDays(1));
        var session = Logged();

        (await Undo(session)).Error.Should().Be(SchedulingErrors.SessionUndoTooLate);

        await NothingHappened();
    }

    [Fact]
    public async Task Another_gyms_desk_cannot_give_a_session_back()
    {
        var session = Disputed();

        (await GiveBack(session, Guid.NewGuid())).Error.Should().Be(SchedulingErrors.SessionNotFound(session.Id));

        session.MemberConfirmation.Should().Be(MemberConfirmationStatus.Disputed);
        await NothingHappened();
    }

    [Fact]
    public async Task A_no_show_is_saved()
    {
        var session = Booked();

        await new MarkNoShowCommandHandler(_sessions, _unitOfWork).Handle(new MarkNoShowCommand(session.Id), CancellationToken.None);

        session.Status.Should().Be(SessionStatus.NoShow);
        await ShouldBeSaved(session);
    }
}
