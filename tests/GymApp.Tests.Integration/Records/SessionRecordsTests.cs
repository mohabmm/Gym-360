using GymApp.Common.Application.Time;
using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.Enums;
using GymApp.Modules.Scheduling.Domain.Repositories;
using GymApp.Modules.Scheduling.Domain.ValueObjects;
using GymApp.Modules.Scheduling.Infrastructure.Persistence;
using GymApp.Tests.Integration.Abstractions;

namespace GymApp.Tests.Integration.Records;

/// <summary>A coach's and a member's sessions: their own, of the days asked for, in the order they happen.</summary>
public sealed class SessionRecordsTests : RecordsTest
{
    private readonly RecordShelf _shelf;

    public SessionRecordsTests(IntegrationTestWebAppFactory factory) : base(factory) => _shelf = RecordShelf.Of<SchedulingDbContext>(factory);

    private ISessionRepository Sessions => GetService<ISessionRepository>();

    private Func<Session> Booked(DateOnly day, int hour = 18) => () => Session.Create(
        new SessionParticipants(Gym, Coach, Member), new SessionSchedule(day, new TimeOnly(hour, 0), 60), SessionType.PersonalTraining);

    private static (string, object?) Is(SessionStatus status) => (nameof(Session.Status), status);

    private static (string, object?) Said(MemberConfirmationStatus answer) => (nameof(Session.MemberConfirmation), answer);

    [Fact]
    public async Task A_week_shows_the_sessions_of_its_first_and_last_day_in_order()
    {
        var range = new GymDateRange(Gym, Day, Day.AddDays(6));
        var evening = await _shelf.PutAsync(Booked(Day));
        var morning = await _shelf.PutAsync(Booked(Day, 9));
        var last = await _shelf.PutAsync(Booked(Day.AddDays(6), 8));
        var otherCoach = await _shelf.PutAsync(Booked(Day, 10), (nameof(Session.TrainerId), Another));
        var otherMember = await _shelf.PutAsync(Booked(Day, 11), (nameof(Session.MemberId), Another));
        await _shelf.PutNeighboursAsync(Booked(Day),
            (nameof(Session.GymId), Another), (nameof(Session.ScheduledDate), Day.AddDays(-1)), (nameof(Session.ScheduledDate), Day.AddDays(7)));

        (await Sessions.GetByTrainerAsync(Coach, range)).Select(s => s.Id).Should().Equal(morning.Id, otherMember.Id, evening.Id, last.Id);
        (await Sessions.GetByMemberAsync(Member, range)).Select(s => s.Id).Should().Equal(morning.Id, otherCoach.Id, evening.Id, last.Id);
        (await Sessions.GetByGymAsync(range)).Should().HaveCount(5);
    }

    [Fact]
    public async Task Next_sessions_start_today_and_leave_out_the_ones_that_will_not_happen()
    {
        var today = GymCalendar.LocalDate(DateTime.UtcNow);
        var tomorrow = await _shelf.PutAsync(Booked(today.AddDays(1)), Is(SessionStatus.Confirmed));
        var now = await _shelf.PutAsync(Booked(today), Is(SessionStatus.InProgress));
        await _shelf.PutAsync(Booked(today.AddDays(-1)));
        await _shelf.PutNeighboursAsync(Booked(today.AddDays(1)),
            Is(SessionStatus.CancelledByTrainer), Is(SessionStatus.CancelledByMember), Is(SessionStatus.LateCancelled), Is(SessionStatus.NoShow), Is(SessionStatus.Completed));
        await _shelf.PutAsync(Booked(today), (nameof(Session.TrainerId), Another), (nameof(Session.MemberId), Another));

        (await Sessions.GetUpcomingByTrainerAsync(Coach)).Select(s => s.Id).Should().Equal(now.Id, tomorrow.Id);
        (await Sessions.GetUpcomingByMemberAsync(Member)).Select(s => s.Id).Should().Equal(now.Id, tomorrow.Id);
    }

    [Fact]
    public async Task A_coachs_month_counts_sessions_given_and_the_ones_taken_back()
    {
        var range = new GymDateRange(Gym, Day, Day);
        await _shelf.PutAsync(Booked(Day), Is(SessionStatus.Completed), Said(MemberConfirmationStatus.Confirmed));
        await _shelf.PutAsync(Booked(Day), Is(SessionStatus.Completed), Said(MemberConfirmationStatus.Reversed));
        await _shelf.PutAsync(Booked(Day), Is(SessionStatus.Completed), Said(MemberConfirmationStatus.Reversed), (nameof(Session.TrainerId), Another));
        await _shelf.PutAsync(Booked(Day), Is(SessionStatus.NoShow), Said(MemberConfirmationStatus.Reversed));

        (await Sessions.GetCountByStatusAsync(Coach, SessionStatus.Completed, range)).Should().Be(2);
        (await Sessions.GetCountByStatusAsync(Coach, SessionStatus.NoShow, range)).Should().Be(1);
        (await Sessions.GetReversedCountAsync(Coach, range)).Should().Be(1);
    }

    private Func<Session> Logged(DateOnly day, int hour = 18) => () => Session.LogCompleted(
        new SessionParticipants(Gym, Coach, Member), new SessionSchedule(day, new TimeOnly(hour, 0), 60), "Legs");

    [Fact]
    public async Task Logging_the_same_session_twice_finds_the_first_one_unless_it_was_taken_back()
    {
        var pair = new SessionParticipants(Gym, Coach, Member);
        var at = new SessionSchedule(Day, new TimeOnly(18, 0), 60);
        (string, object?)[] quick = [(nameof(Session.IsQuickLog), true)];
        foreach (var other in new (string, object?)[]
                 {
                     (nameof(Session.GymId), Another), (nameof(Session.TrainerId), Another), (nameof(Session.MemberId), Another), (nameof(Session.IsQuickLog), false),
                     (nameof(Session.ScheduledDate), Day.AddDays(1)), (nameof(Session.ScheduledTime), new TimeOnly(19, 0)), Said(MemberConfirmationStatus.Reversed),
                 })
            await _shelf.PutAsync(Logged(Day), [.. quick, other]);
        (await Sessions.FindQuickLogAtAsync(pair, at)).Should().BeNull();

        var logged = await _shelf.PutAsync(Logged(Day), quick);

        (await Sessions.FindQuickLogAtAsync(pair, at))!.Id.Should().Be(logged.Id);
    }

    [Fact]
    public async Task A_second_tap_right_after_logging_finds_the_newest_log_of_that_pair()
    {
        (string, object?) Made(DateTime moment) => (nameof(Session.CreatedAt), moment);
        (string, object?) quick = (nameof(Session.IsQuickLog), true);
        await _shelf.PutAsync(Logged(Day), quick, Made(Noon.AddSeconds(-1)));
        await _shelf.PutAsync(Logged(Day), quick, Made(Noon.AddMinutes(9)), (nameof(Session.TrainerId), Another));
        await _shelf.PutAsync(Logged(Day), quick, Made(Noon.AddMinutes(9)), (nameof(Session.MemberId), Another));
        await _shelf.PutAsync(Logged(Day), (nameof(Session.IsQuickLog), false), Made(Noon.AddMinutes(9)));
        await _shelf.PutAsync(Logged(Day), quick, Made(Noon.AddMinutes(9)), Said(MemberConfirmationStatus.Reversed));
        (await Sessions.FindRecentQuickLogAsync(Coach, Member, Noon)).Should().BeNull();

        await _shelf.PutAsync(Logged(Day), quick, Made(Noon));
        var newest = await _shelf.PutAsync(Logged(Day), quick, Made(Noon.AddMinutes(1)));

        (await Sessions.FindRecentQuickLogAsync(Coach, Member, Noon))!.Id.Should().Be(newest.Id);
    }

    [Fact]
    public async Task The_desk_reviews_its_own_gyms_disputes_newest_first()
    {
        var disputed = Said(MemberConfirmationStatus.Disputed);
        var morning = await _shelf.PutAsync(Logged(Day, 9), disputed);
        var evening = await _shelf.PutAsync(Logged(Day), disputed);
        var before = await _shelf.PutAsync(Logged(Day.AddDays(-1), 20), disputed);
        await _shelf.PutAsync(Logged(Day), disputed, (nameof(Session.GymId), Another));
        await _shelf.PutAsync(Logged(Day), Said(MemberConfirmationStatus.Pending));

        (await Sessions.GetByMemberConfirmationAsync(Gym, MemberConfirmationStatus.Disputed)).Select(s => s.Id)
            .Should().Equal(evening.Id, morning.Id, before.Id);
    }

    [Fact]
    public async Task Exercise_progress_reads_the_members_finished_sessions_that_have_exercises()
    {
        Func<Session> WithExercise(int daysAgo) => () =>
        {
            var session = Logged(Day.AddDays(-daysAgo))();
            session.AddExerciseLog(new ExerciseLogDetails { ExerciseName = "Squat", OrderIndex = 0, Sets = 3, Reps = "10" }).IsSuccess.Should().BeTrue();
            return session;
        };
        var recent = await _shelf.PutAsync(WithExercise(1));
        var old = await _shelf.PutAsync(WithExercise(9));
        await _shelf.PutAsync(Logged(Day));
        await _shelf.PutNeighboursAsync(WithExercise(2), (nameof(Session.GymId), Another), (nameof(Session.MemberId), Another), Is(SessionStatus.CancelledByMember));

        var read = await Sessions.GetCompletedWithExerciseLogsByMemberAsync(new MemberInGym(Gym, Member));

        read.Select(s => s.Id).Should().Equal(old.Id, recent.Id);
        read.Should().OnlyContain(s => s.ExerciseLogs.Count == 1);
    }

    [Fact]
    public async Task Whether_a_coach_ever_trained_a_member_is_asked_about_that_pair_in_that_gym()
    {
        await _shelf.PutNeighboursAsync(Booked(Day),
            (nameof(Session.GymId), Another), (nameof(Session.TrainerId), Another), (nameof(Session.MemberId), Another));
        Task<bool> TrainedAsync() => Sessions.HasSessionWithMemberAsync(new SessionParticipants(Gym, Coach, Member));
        (await TrainedAsync()).Should().BeFalse();

        await _shelf.PutAsync(Booked(Day));

        (await TrainedAsync()).Should().BeTrue();
    }

    [Fact]
    public async Task A_coachs_working_hours_are_kept_per_gym()
    {
        TrainerAvailability Hours() => TrainerAvailability.Create(Coach, Gym);
        await _shelf.PutNeighboursAsync(Hours, (nameof(TrainerAvailability.GymId), Another), (nameof(TrainerAvailability.TrainerId), Another));
        var hours = GetService<ITrainerAvailabilityRepository>();
        (await hours.GetByTrainerAndGymAsync(Coach, Gym)).Should().BeNull();

        var here = await _shelf.PutAsync(Hours);

        (await hours.GetByTrainerAndGymAsync(Coach, Gym))!.Id.Should().Be(here.Id);
    }
}
