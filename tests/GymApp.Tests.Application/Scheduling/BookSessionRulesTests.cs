using GymApp.Common.Domain;
using GymApp.Modules.Scheduling.Application.Abstractions;
using GymApp.Modules.Scheduling.Application.Commands.BookSession;
using GymApp.Modules.Scheduling.Application.Contracts;
using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.Enums;
using GymApp.Modules.Scheduling.Domain.Errors;
using GymApp.Modules.Scheduling.Domain.Repositories;
using GymApp.Modules.Scheduling.Domain.ValueObjects;

namespace GymApp.Tests.Application.Scheduling;

/// <summary>
/// A member books a time with a coach. The coach works Mondays 10:00 to 23:59, one-hour sessions
/// with a 15-minute break after each; the member has one session left to book.
/// </summary>
public sealed class BookSessionRulesTests
{
    private static readonly Guid Gym = Guid.NewGuid();
    private static readonly Guid Coach = Guid.NewGuid();
    private static readonly Guid Member = Guid.NewGuid();
    private static readonly DateOnly Monday = new(2026, 12, 28);

    private readonly ISessionRepository _sessions = Substitute.For<ISessionRepository>();
    private readonly ITrainerAvailabilityRepository _availabilities = Substitute.For<ITrainerAvailabilityRepository>();
    private readonly ISchedulingUnitOfWork _unitOfWork = Substitute.For<ISchedulingUnitOfWork>();
    private readonly ISessionPackageService _packages = Substitute.For<ISessionPackageService>();
    private readonly TrainerAvailability _availability = TrainerAvailability.Create(Coach, Gym);
    private Session? _saved;

    public BookSessionRulesTests()
    {
        _availability.AddSlot(DayOfWeek.Monday, new TimeOnly(10, 0), new TimeOnly(23, 59));
        _availabilities.GetByTrainerAndGymAsync(Coach, Gym, Arg.Any<CancellationToken>()).Returns(_availability);
        _packages.GetBookableSessionsAsync(new MemberInGym(Gym, Member), Arg.Any<CancellationToken>()).Returns(1);
        _sessions.GetByDateAndTrainerAsync(Coach, Monday, Arg.Any<CancellationToken>()).Returns([]);
        _sessions.AddAsync(Arg.Do<Session>(s => _saved = s), Arg.Any<CancellationToken>());
    }

    private static readonly BookSessionCommand AtSix = new(Gym, Coach, Member, Monday, new TimeOnly(18, 0), 60, "personaltraining", "Legs");

    private Task<Result<Guid>> Book(BookSessionCommand request) =>
        new BookSessionCommandHandler(_sessions, _availabilities, _unitOfWork, _packages).Handle(request, CancellationToken.None);

    private Task<Result<Guid>> Book(TimeOnly time) => Book(AtSix with { Time = time });

    private Session CoachAlreadyHas(TimeOnly time)
    {
        var session = Session.Create(
            new SessionParticipants(Gym, Coach, Guid.NewGuid()),
            new SessionSchedule(Monday, time, 60),
            SessionType.PersonalTraining);
        _sessions.GetByDateAndTrainerAsync(Coach, Monday, Arg.Any<CancellationToken>()).Returns([session]);
        return session;
    }

    private async Task ShouldBeRefused(Task<Result<Guid>> booking, string code)
    {
        (await booking).Error.Code.Should().Be(code);
        _saved.Should().BeNull();
        await _unitOfWork.DidNotReceiveWithAnyArgs().SaveChangesAsync(default);
    }

    [Fact]
    public async Task A_free_time_is_booked_for_that_member_and_saved()
    {
        var result = await Book(AtSix);

        result.Value.Should().Be(_saved!.Id);
        _saved.Should().BeEquivalentTo(new
        {
            GymId = Gym, TrainerId = Coach, MemberId = Member, ScheduledDate = Monday, ScheduledTime = new TimeOnly(18, 0),
            DurationMinutes = 60, Focus = "Legs", Status = SessionStatus.Pending, SessionType = SessionType.PersonalTraining,
        });
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Theory]
    [InlineData(0)]
    [InlineData(-1)]
    public async Task A_member_with_no_sessions_left_to_book_is_refused(int bookable)
    {
        _packages.GetBookableSessionsAsync(new MemberInGym(Gym, Member), Arg.Any<CancellationToken>()).Returns(bookable);

        await ShouldBeRefused(Book(AtSix), "SESSION_PACKAGE.NO_CAPACITY");
    }

    [Fact]
    public async Task An_unknown_kind_of_session_is_refused()
    {
        await ShouldBeRefused(Book(AtSix with { SessionType = "Swimming" }), "Scheduling.InvalidSessionType");
        await ShouldBeRefused(Book(AtSix with { SessionType = "99" }), "Scheduling.InvalidSessionType");
    }

    [Fact]
    public async Task An_expired_or_unknown_package_books_nothing()
    {
        var expired = Guid.NewGuid();
        var unknown = Guid.NewGuid();
        _packages.GetPackageStatusAsync(expired, Arg.Any<CancellationToken>()).Returns(new SessionPackageStatusDto(expired, Member, "Expired", null));
        _packages.GetPackageStatusAsync(unknown, Arg.Any<CancellationToken>()).Returns((SessionPackageStatusDto?)null);

        await ShouldBeRefused(Book(AtSix with { SessionPackageId = expired }), "SESSION_PACKAGE.EXPIRED");
        await ShouldBeRefused(Book(AtSix with { SessionPackageId = unknown }), "SESSION_PACKAGE.NOT_FOUND");
    }

    // Packages are marked expired by a daily job; until it runs, the date itself decides.
    [Fact]
    public async Task A_package_past_its_date_books_nothing_even_before_it_is_marked_expired()
    {
        (await BookFromPackageEnding(DateTime.UtcNow.AddDays(-1))).IsSuccess.Should().BeFalse();
        (await BookFromPackageEnding(DateTime.UtcNow.AddDays(1))).IsSuccess.Should().BeTrue();
    }

    private Task<Result<Guid>> BookFromPackageEnding(DateTime end)
    {
        var package = Guid.NewGuid();
        _packages.GetPackageStatusAsync(package, Arg.Any<CancellationToken>()).Returns(new SessionPackageStatusDto(package, Member, "Active", end));
        return Book(AtSix with { SessionPackageId = package });
    }

    // 18:00 to 19:00, then the coach's 15-minute break: free again at 19:15, and the last start
    // that still leaves the break before 18:00 is 16:45.
    public static TheoryData<TimeOnly> TakenAroundSix => new() { new TimeOnly(18, 0), new TimeOnly(19, 0), new TimeOnly(19, 14), new TimeOnly(16, 46) };

    [Theory]
    [MemberData(nameof(TakenAroundSix))]
    public async Task A_booked_hour_and_the_break_around_it_are_taken(TimeOnly time)
    {
        CoachAlreadyHas(AtSix.Time);

        await ShouldBeRefused(Book(time), SchedulingErrors.SessionAlreadyBooked.Code);
    }

    public static TheoryData<TimeOnly> FreeAroundSix => new() { new TimeOnly(19, 15), new TimeOnly(16, 45) };

    [Theory]
    [MemberData(nameof(FreeAroundSix))]
    public async Task Right_after_and_right_before_the_break_is_free(TimeOnly time)
    {
        CoachAlreadyHas(AtSix.Time);

        (await Book(time)).IsSuccess.Should().BeTrue();
    }

    // The last session of the night ends (with its break) after midnight. The end used to wrap round
    // to 00:10, "before" every other time, so the same hour could be booked by a second member.
    public static TheoryData<TimeOnly> LateNight => new() { new TimeOnly(22, 55), new TimeOnly(22, 30), new TimeOnly(21, 45) };

    [Theory]
    [MemberData(nameof(LateNight))]
    public async Task The_last_session_of_the_night_cannot_be_booked_twice(TimeOnly time)
    {
        CoachAlreadyHas(new TimeOnly(22, 55));

        await ShouldBeRefused(Book(time), SchedulingErrors.SessionAlreadyBooked.Code);
    }

    [Fact]
    public async Task A_cancelled_session_frees_its_time()
    {
        CoachAlreadyHas(AtSix.Time).Cancel(new SessionCancellation("Sick", Member, false));

        (await Book(AtSix)).IsSuccess.Should().BeTrue();
    }

    // 23:30 + 1 hour is 00:30, after the coach has gone home at 23:59; it used to read as "00:30 is
    // before 23:59" and was accepted.
    public static TheoryData<TimeOnly> OutsideHours => new() { new TimeOnly(9, 59), new TimeOnly(23, 0), new TimeOnly(23, 30) };

    [Theory]
    [MemberData(nameof(OutsideHours))]
    public async Task A_session_that_does_not_fit_the_coachs_hours_is_refused(TimeOnly time) =>
        await ShouldBeRefused(Book(time), SchedulingErrors.SlotNotAvailable.Code);

    [Fact]
    public async Task A_day_the_coach_blocked_cannot_be_booked()
    {
        _availability.BlockDate(Monday, "Travel");

        await ShouldBeRefused(Book(AtSix), SchedulingErrors.SlotNotAvailable.Code);
    }
}
