using GymApp.Common.Application.Messaging;
using GymApp.Modules.Scheduling.Application.Abstractions;
using GymApp.Modules.Scheduling.Application.Commands.RejectSessionDispute;
using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.Enums;
using GymApp.Modules.Scheduling.Domain.Errors;
using GymApp.Modules.Scheduling.Domain.Repositories;
using GymApp.Modules.Scheduling.Domain.ValueObjects;
using GymApp.Modules.Scheduling.IntegrationEvents;

namespace GymApp.Tests.Application.Scheduling;

/// <summary>
/// POST /scheduling/sessions/{id}/dispute/reject: the desk checked a disputed session and it did
/// happen. Before, a dispute could only be reversed, so such a session never left the review list.
/// </summary>
public class RejectSessionDisputeCommandHandlerTests
{
    private static readonly Guid Gym = Guid.NewGuid();
    private static readonly Guid Member = Guid.NewGuid();

    private readonly ISessionRepository _sessions = Substitute.For<ISessionRepository>();
    private readonly IIntegrationEventPublisher _events = Substitute.For<IIntegrationEventPublisher>();
    private readonly ISchedulingUnitOfWork _unitOfWork = Substitute.For<ISchedulingUnitOfWork>();

    private Session Stored(bool disputed)
    {
        var session = Session.LogCompleted(
            new SessionParticipants(Gym, Guid.NewGuid(), Member),
            new SessionSchedule(new DateOnly(2026, 11, 12), new TimeOnly(18, 0), 60),
            notes: null);
        if (disputed)
            session.DisputeByMember(new MemberResponse(Member, DateTime.UtcNow, "I was not there"));
        _sessions.GetByIdAsync(session.Id, Arg.Any<CancellationToken>()).Returns(session);
        return session;
    }

    private Task<GymApp.Common.Domain.Result> Reject(Guid sessionId, Guid? gymId = null) =>
        new RejectSessionDisputeCommandHandler(_sessions, _events, _unitOfWork)
            .Handle(new RejectSessionDisputeCommand(sessionId, gymId ?? Gym), CancellationToken.None);

    [Fact]
    public async Task The_member_who_objected_is_told_what_became_of_it()
    {
        var session = Stored(disputed: true);

        await Reject(session.Id);

        _events.Received(1).Enqueue(Arg.Is<SessionDisputeRejectedIntegrationEvent>(e => e.SessionId == session.Id && e.MemberId == Member));
    }

    [Fact]
    public async Task A_disputed_session_becomes_confirmed_and_is_saved()
    {
        var session = Stored(disputed: true);

        var result = await Reject(session.Id);

        result.IsSuccess.Should().BeTrue();
        session.MemberConfirmation.Should().Be(MemberConfirmationStatus.Confirmed);
        _sessions.Received(1).Update(session);
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task A_session_that_is_not_disputed_is_refused_and_nothing_is_saved()
    {
        var session = Stored(disputed: false);

        var result = await Reject(session.Id);

        result.Error.Should().Be(SchedulingErrors.SessionNotDisputed);
        await _unitOfWork.DidNotReceiveWithAnyArgs().SaveChangesAsync(default);
    }

    [Fact]
    public async Task Another_gyms_session_is_not_found()
    {
        var session = Stored(disputed: true);

        var result = await Reject(session.Id, gymId: Guid.NewGuid());

        result.Error.Code.Should().Be("Scheduling.SessionNotFound");
        session.MemberConfirmation.Should().Be(MemberConfirmationStatus.Disputed);
    }
}
