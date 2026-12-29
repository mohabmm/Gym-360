using GymApp.Modules.Identity.Shared;
using GymApp.Modules.Scheduling.Application.Contracts;
using GymApp.Modules.Scheduling.Application.DTOs;
using GymApp.Modules.Scheduling.Application.Queries.GetSessions;
using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.Enums;
using GymApp.Modules.Scheduling.Domain.Repositories;
using GymApp.Modules.Scheduling.Domain.ValueObjects;

namespace GymApp.Tests.Application.Scheduling;

/// <summary>GET /scheduling/sessions: which sessions the list loads for the filters it was given.</summary>
public class GetSessionsQueryHandlerTests
{
    private static readonly Guid Gym = Guid.NewGuid();

    private readonly ISessionRepository _sessions = Substitute.For<ISessionRepository>();
    private readonly ISessionPackageLookup _packages = Substitute.For<ISessionPackageLookup>();
    private readonly IUserDisplayLookup _users = Substitute.For<IUserDisplayLookup>();

    private GetSessionsQueryHandler Handler => new(_sessions, new DeskSessionView(_packages, _users));

    private static Session Booked() =>
        Session.Create(
            new SessionParticipants(Gym, Guid.NewGuid(), Guid.NewGuid()),
            new SessionSchedule(DateOnly.FromDateTime(DateTime.UtcNow.AddDays(1)), new TimeOnly(10, 0), 60),
            SessionType.PersonalTraining);

    private static Session Done() => Session.LogCompleted(
        new SessionParticipants(Gym, Guid.NewGuid(), Guid.NewGuid()),
        new SessionSchedule(new DateOnly(2026, 12, 1), new TimeOnly(10, 0), 60),
        notes: null);

    // The staff list with no trainer or member used to ask for trainer Guid.Empty and came back empty.
    [Fact]
    public async Task With_no_trainer_or_member_the_whole_gym_is_listed()
    {
        _sessions.GetByGymAsync(Arg.Is<GymDateRange>(r => r.GymId == Gym), Arg.Any<CancellationToken>())
            .Returns(new[] { Booked(), Booked() });

        var result = await Handler.Handle(
            new GetSessionsQuery(Gym, TrainerId: null, MemberId: null, From: null, To: null, Status: null, Page: 1, PageSize: 20),
            CancellationToken.None);

        result.Value.TotalCount.Should().Be(2);
        await _sessions.DidNotReceiveWithAnyArgs().GetByTrainerAsync(default, default!, default);
    }

    // X-11: a coach reads his own sessions with one member; the member used to be ignored next to a coach.
    [Fact]
    public async Task A_coach_and_a_member_together_list_the_sessions_they_had_with_each_other()
    {
        var together = Booked();
        _sessions.GetByTrainerAsync(together.TrainerId, Arg.Any<GymDateRange>(), Arg.Any<CancellationToken>())
            .Returns(new[] { together, Booked() });

        var result = await Handler.Handle(
            new GetSessionsQuery(Gym, together.TrainerId, together.MemberId, null, null, null, 1, 20), CancellationToken.None);

        result.Value.Items.Should().ContainSingle().Which.Id.Should().Be(together.Id);
    }

    // Three sessions: waiting for the coach, done and waiting for the member, done and confirmed.
    [Theory]
    [InlineData("Pending", null, 1)]
    [InlineData("completed", null, 2)]
    [InlineData(null, "Pending", 1)]
    [InlineData("Completed", "Confirmed", 1)]
    [InlineData(null, null, 3)]
    [InlineData("", " ", 3)]
    public async Task A_status_or_confirmation_filter_shows_only_those(string? status, string? confirmation, int count)
    {
        var confirmed = Done();
        confirmed.ConfirmByMember(new MemberResponse(confirmed.MemberId, DateTime.UtcNow, null));
        _sessions.GetByGymAsync(Arg.Any<GymDateRange>(), Arg.Any<CancellationToken>()).Returns(new[] { Booked(), Done(), confirmed });

        var result = await Handler.Handle(
            new GetSessionsQuery(Gym, null, null, null, null, status, 1, 20, confirmation), CancellationToken.None);

        result.Value.TotalCount.Should().Be(count);
    }

    private async Task<SessionDto> ReadAsync(Session session, SessionReader reader)
    {
        _sessions.GetByGymAsync(Arg.Any<GymDateRange>(), Arg.Any<CancellationToken>()).Returns(new[] { session });
        var asked = new GetSessionsQuery(Gym, null, null, null, null, null, 1, 20) { Reader = reader };
        return (await Handler.Handle(asked, CancellationToken.None)).Value.Items.Single();
    }

    // D-21: a session taken back was only crossed out; nobody could see who did it, when and why.
    [Fact]
    public async Task A_session_taken_back_says_who_when_and_why_to_the_desk_and_which_package_it_was_in()
    {
        var (noha, package) = (Guid.NewGuid(), Guid.NewGuid());
        var session = Done();
        session.TakeBack("اتسجلت لعضو تاني", noha);
        _packages.PackagesOfAsync(default!).ReturnsForAnyArgs(new Dictionary<Guid, Guid> { [session.Id] = package });
        _users.GetDisplayNamesAsync(default!).ReturnsForAnyArgs(
            new Dictionary<Guid, UserDisplay> { [noha] = new(noha, "نهى سمير", null) });

        var shown = await ReadAsync(session, SessionReader.Desk);

        shown.TakenBack.Should().Be(new SessionTakenBackDto(
            session.CancelledAt, ByCoach: false, AfterObjection: false, "اتسجلت لعضو تاني", "نهى سمير"));
        shown.PackageId.Should().Be(package);
    }

    [Fact]
    public async Task The_coach_reads_the_reason_and_the_member_only_that_it_was_taken_back()
    {
        var session = Done();
        session.TakeBack("كلام مع العميل", Guid.NewGuid());

        (await ReadAsync(session, SessionReader.Coach)).TakenBack!.Reason.Should().Be("كلام مع العميل");
        var forMember = await ReadAsync(session, SessionReader.Member);
        (forMember.TakenBack!.Reason, forMember.TakenBack.ByName, forMember.PackageId).Should().Be((null, null, null));
        forMember.TakenBack.At.Should().NotBeNull();
    }

    [Fact]
    public async Task One_the_member_objected_to_gives_their_words_as_the_reason_and_one_the_coach_undid_says_so()
    {
        var objected = Done();
        objected.DisputeByMember(new MemberResponse(objected.MemberId, DateTime.UtcNow, "ماحضرتش"));
        objected.TakeBack(staffId: Guid.NewGuid());
        var undone = Session.LogCompleted(
            new SessionParticipants(Gym, Guid.NewGuid(), Guid.NewGuid()),
            new SessionSchedule(DateOnly.FromDateTime(DateTime.UtcNow), new TimeOnly(1, 0), 60), notes: null);
        undone.UndoByCoach(new GymDay(DateOnly.FromDateTime(DateTime.UtcNow), DateTime.UtcNow.AddHours(-1)));
        _users.GetDisplayNamesAsync(default!).ReturnsForAnyArgs(new Dictionary<Guid, UserDisplay>());
        _packages.PackagesOfAsync(default!).ReturnsForAnyArgs(new Dictionary<Guid, Guid>());

        var afterObjection = (await ReadAsync(objected, SessionReader.Desk)).TakenBack!;
        (afterObjection.AfterObjection, afterObjection.ByCoach, afterObjection.Reason).Should().Be((true, false, "ماحضرتش"));
        var byCoach = (await ReadAsync(undone, SessionReader.Desk)).TakenBack!;
        (byCoach.AfterObjection, byCoach.ByCoach).Should().Be((false, true));
    }
}
