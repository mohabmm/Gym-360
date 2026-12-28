using FluentAssertions;
using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.Enums;
using GymApp.Modules.Scheduling.Domain.Errors;
using GymApp.Modules.Scheduling.Domain.Events;
using GymApp.Modules.Scheduling.Domain.ValueObjects;

namespace GymApp.Tests.Domain.Scheduling;

/// <summary>pt.dual_session_logging: coach one-tap log, trainee confirm / dispute, desk reverse or reject the dispute.</summary>
public sealed class SessionDualLoggingTests
{
    private static readonly Guid MemberId = Guid.NewGuid();

    private static Session QuickLogged() =>
        Session.LogCompleted(
            new SessionParticipants(Guid.NewGuid(), Guid.NewGuid(), MemberId),
            new SessionSchedule(new DateOnly(2026, 11, 12), new TimeOnly(18, 0), 60),
            notes: "Legs");

    [Fact]
    public void Quick_log_creates_a_completed_session_awaiting_the_trainee()
    {
        var session = QuickLogged();

        session.Status.Should().Be(SessionStatus.Completed);
        session.IsQuickLog.Should().BeTrue();
        session.MemberConfirmation.Should().Be(MemberConfirmationStatus.Pending);
        session.Focus.Should().Be("Legs");
        session.GetDomainEvents().Should().ContainSingle(e => e is SessionCompletedDomainEvent);
    }

    [Fact]
    public void Trainee_confirms_once()
    {
        var session = QuickLogged();

        session.ConfirmByMember(new MemberResponse(MemberId, DateTime.UtcNow)).IsSuccess.Should().BeTrue();
        session.MemberConfirmation.Should().Be(MemberConfirmationStatus.Confirmed);

        session.ConfirmByMember(new MemberResponse(MemberId, DateTime.UtcNow)).IsFailure.Should().BeTrue();
    }

    [Fact]
    public void Someone_else_cannot_confirm()
    {
        var session = QuickLogged();

        session.ConfirmByMember(new MemberResponse(Guid.NewGuid(), DateTime.UtcNow)).IsFailure.Should().BeTrue();
        session.MemberConfirmation.Should().Be(MemberConfirmationStatus.Pending);
    }

    [Fact]
    public void Dispute_then_desk_reverse_raises_reversed_event()
    {
        var session = QuickLogged();
        session.ClearDomainEvents();

        session.DisputeByMember(new MemberResponse(MemberId, DateTime.UtcNow, "I was not there")).IsSuccess.Should().BeTrue();
        session.DisputeReason.Should().Be("I was not there");
        session.ReverseDisputed().IsSuccess.Should().BeTrue();

        session.MemberConfirmation.Should().Be(MemberConfirmationStatus.Reversed);
        session.GetDomainEvents().Should().ContainSingle(e => e is SessionReversedDomainEvent);
    }

    [Fact]
    public void Only_disputed_sessions_can_be_reversed()
    {
        var session = QuickLogged();

        session.ReverseDisputed().IsFailure.Should().BeTrue();
    }

    // The desk checked and the session did happen: before, a dispute could only be reversed,
    // so such a session stayed on the review list for good.
    [Fact]
    public void Desk_rejects_a_dispute_and_the_session_counts_as_confirmed()
    {
        var session = QuickLogged();
        session.DisputeByMember(new MemberResponse(MemberId, DateTime.UtcNow, "I was not there"));
        session.ClearDomainEvents();

        session.RejectDispute().IsSuccess.Should().BeTrue();

        session.MemberConfirmation.Should().Be(MemberConfirmationStatus.Confirmed);
        session.Status.Should().Be(SessionStatus.Completed);
        session.GetDomainEvents().Should().BeEmpty("nothing is given back to the package");
        session.ReverseDisputed().Error.Should().Be(SchedulingErrors.SessionNotDisputed);
    }

    [Fact]
    public void Only_a_disputed_session_can_have_its_dispute_rejected()
    {
        var session = QuickLogged();

        session.RejectDispute().Error.Should().Be(SchedulingErrors.SessionNotDisputed);
        session.MemberConfirmation.Should().Be(MemberConfirmationStatus.Pending);
    }

    [Fact]
    public void Booked_session_completed_normally_also_asks_the_trainee_to_confirm()
    {
        var session = Session.Create(
            new SessionParticipants(Guid.NewGuid(), Guid.NewGuid(), MemberId),
            new SessionSchedule(new DateOnly(2030, 1, 1), new TimeOnly(10, 0), 60),
            SessionType.PersonalTraining);
        session.MemberConfirmation.Should().Be(MemberConfirmationStatus.None);

        session.Confirm(new DateTime(2029, 12, 31));
        session.StartSession(new DateTime(2030, 1, 1, 10, 0, 0), new EarlyStartPolicy(15, false));
        session.Complete();

        session.MemberConfirmation.Should().Be(MemberConfirmationStatus.Pending);
    }

    [Fact]
    public void One_slot_has_one_id_until_the_desk_reverses_the_session_recorded_in_it()
    {
        var slot = SlotAt(new TimeOnly(18, 0));

        SlotAt(new TimeOnly(18, 0)).SessionId().Should().Be(slot.SessionId());
        SlotAt(new TimeOnly(18, 15)).SessionId().Should().NotBe(slot.SessionId());
        (slot with { TimesReversed = 1 }).SessionId().Should().NotBe(slot.SessionId(), "the coach may record it again");
    }

    private static QuickLogSlot SlotAt(TimeOnly start) => new(
        new SessionParticipants(Guid.Parse("11111111-1111-1111-1111-111111111111"), Guid.Empty, Guid.Empty),
        new SessionSchedule(new DateOnly(2026, 11, 12), start, 60),
        TimesReversed: 0);
}
