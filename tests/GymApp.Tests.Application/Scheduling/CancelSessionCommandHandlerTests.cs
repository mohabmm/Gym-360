using GymApp.Common.Application.Abstractions;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Scheduling.Application.Abstractions;
using GymApp.Modules.Scheduling.Application.Commands.CancelSession;
using GymApp.Modules.Scheduling.Application.Contracts;
using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.Enums;
using GymApp.Modules.Scheduling.Domain.Repositories;
using GymApp.Modules.Scheduling.Domain.ValueObjects;
using GymApp.Modules.Scheduling.IntegrationEvents;

namespace GymApp.Tests.Application.Scheduling;

/// <summary>
/// Each gym sets how late a member may cancel for free (FOUNDER_DECISIONS Q5); later than that, a
/// session the coach had accepted is taken off the package. The session is Sunday 3 January 2027,
/// 20:00 in Cairo (18:00 UTC).
/// </summary>
public class CancelSessionCommandHandlerTests
{
    private static readonly DateTime SessionStartUtc = new(2027, 1, 3, 18, 0, 0, DateTimeKind.Utc);

    private readonly ISessionRepository _sessionRepository = Substitute.For<ISessionRepository>();
    private readonly IGymSessionPolicyService _gymSessionPolicyService = Substitute.For<IGymSessionPolicyService>();
    private readonly IDateTimeProvider _dateTimeProvider = Substitute.For<IDateTimeProvider>();
    private readonly ISchedulingUnitOfWork _unitOfWork = Substitute.For<ISchedulingUnitOfWork>();
    private readonly IIntegrationEventPublisher _integrationEvents = Substitute.For<IIntegrationEventPublisher>();
    private readonly CancelSessionCommandHandler _sut;

    public CancelSessionCommandHandlerTests()
    {
        _sut = new CancelSessionCommandHandler(
            _sessionRepository, _gymSessionPolicyService, _dateTimeProvider, _unitOfWork, _integrationEvents);
    }

    private Session SessionStartingIn(TimeSpan untilStart, bool confirmed = true)
    {
        var session = Session.Create(
            new SessionParticipants(Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid()),
            new SessionSchedule(new DateOnly(2027, 1, 3), new TimeOnly(20, 0), 60),
            SessionType.PersonalTraining,
            "General");
        if (confirmed)
            session.Confirm(DateTime.MinValue);
        _sessionRepository.GetByIdAsync(session.Id, Arg.Any<CancellationToken>()).Returns(session);
        _dateTimeProvider.UtcNow.Returns(SessionStartUtc - untilStart);
        return session;
    }

    private void GymAllowsFreeCancelUntil(Session session, int hours) =>
        _gymSessionPolicyService.GetPolicyAsync(session.GymId, Arg.Any<CancellationToken>())
            .Returns(new GymSessionPolicyDto(hours, NoshowThreshold: 3, NoshowWindowDays: 30, NoshowAction: "suspend"));

    private Task<Result> Cancel(Session session, Guid by, string? reason = "Traffic") =>
        _sut.Handle(new CancelSessionCommand(session.Id, by, reason), CancellationToken.None);

    [Fact]
    public async Task Handle_SessionNotFound_ReturnsFailure()
    {
        var result = await _sut.Handle(new CancelSessionCommand(Guid.NewGuid(), Guid.NewGuid(), "Sick"), CancellationToken.None);

        result.IsFailure.Should().BeTrue();
        result.Error.Code.Should().Be("Scheduling.SessionNotFound");
    }

    // A gym with a 48-hour or 6-hour rule gets its own rule, not 24 hours. Exactly on time is free.
    [Theory]
    [InlineData(48, 47, SessionStatus.LateCancelled)]
    [InlineData(48, 48, SessionStatus.CancelledByMember)]
    [InlineData(6, 7, SessionStatus.CancelledByMember)]
    [InlineData(6, 5, SessionStatus.LateCancelled)]
    [InlineData(0, 1, SessionStatus.CancelledByMember)]
    public async Task Handle_WithConfigurableCancelPolicy_UsesGymPolicy(int freeUntilHours, int hoursBefore, SessionStatus expected)
    {
        var session = SessionStartingIn(TimeSpan.FromHours(hoursBefore));
        GymAllowsFreeCancelUntil(session, freeUntilHours);

        await Cancel(session, session.MemberId);

        session.Status.Should().Be(expected);
    }

    [Theory]
    [InlineData(23, SessionStatus.LateCancelled)]
    [InlineData(25, SessionStatus.CancelledByMember)]
    public async Task Handle_DefaultPolicyWhenNoGymPolicy_Uses24HDefault(int hoursBefore, SessionStatus expected)
    {
        var session = SessionStartingIn(TimeSpan.FromHours(hoursBefore));

        await Cancel(session, session.MemberId);

        session.Status.Should().Be(expected);
    }

    [Fact]
    public async Task Handle_MemberCancelsConfirmedSessionInsideWindow_IsLateCancelAndTakesASession()
    {
        var session = SessionStartingIn(TimeSpan.FromHours(2));

        await Cancel(session, session.MemberId);

        session.Status.Should().Be(SessionStatus.LateCancelled);
        session.CancellationReason.Should().Be("Traffic");
        _integrationEvents.Received(1).Enqueue(new SessionLateCancelledIntegrationEvent(
            session.Id, session.TrainerId, session.MemberId, session.GymId, session.MemberId, session.ScheduledDate));
        _sessionRepository.Received(1).Update(session);
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Handle_CancelledTwice_TakesNothingTheSecondTime()
    {
        var session = SessionStartingIn(TimeSpan.FromHours(2));
        await Cancel(session, session.MemberId);
        _integrationEvents.ClearReceivedCalls();
        _unitOfWork.ClearReceivedCalls();

        var again = await Cancel(session, session.MemberId);

        again.IsFailure.Should().BeTrue();
        _integrationEvents.DidNotReceiveWithAnyArgs().Enqueue(default!);
        await _unitOfWork.DidNotReceiveWithAnyArgs().SaveChangesAsync(default);
    }

    [Fact]
    public async Task Handle_MemberCancelsInTime_IsSavedAndFree()
    {
        var session = SessionStartingIn(TimeSpan.FromDays(3));

        await Cancel(session, session.MemberId, reason: null);

        session.Status.Should().Be(SessionStatus.CancelledByMember);
        session.CancellationReason.Should().NotBeNullOrEmpty();
        _integrationEvents.DidNotReceiveWithAnyArgs().Enqueue(default!);
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Theory]
    [InlineData(false)] // the coach declines a request
    [InlineData(true)] // the coach cancels a session he had accepted
    public async Task Handle_CoachCancelsInsideWindow_IsPlainCancelWithNoCharge(bool confirmed)
    {
        var session = SessionStartingIn(TimeSpan.FromHours(2), confirmed);

        var result = await Cancel(session, session.TrainerId);

        result.IsSuccess.Should().BeTrue();
        session.Status.Should().Be(SessionStatus.CancelledByTrainer);
        _integrationEvents.DidNotReceive().Enqueue(Arg.Any<IIntegrationEvent>());
    }

    [Fact]
    public async Task Handle_MemberWithdrawsUnacceptedRequestInsideWindow_IsPlainCancel()
    {
        var session = SessionStartingIn(TimeSpan.FromHours(2), confirmed: false);

        await Cancel(session, session.MemberId);

        session.Status.Should().Be(SessionStatus.CancelledByMember);
        _integrationEvents.DidNotReceive().Enqueue(Arg.Any<IIntegrationEvent>());
    }
}
