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
        _packages.GetBookableSessionsAsync(Member, Gym, Arg.Any<CancellationToken>()).Returns(1);
        _sessions.GetByDateAndTrainerAsync(Coach, Monday, Arg.Any<CancellationToken>()).Returns([]);
        _sessions.AddAsync(Arg.Do<Session>(s => _saved = s), Arg.Any<CancellationToken>());
    }

    private Task<Result<Guid>> Book(string time, Guid? packageId = null) =>
        new BookSessionCommandHandler(_sessions, _availabilities, _unitOfWork, _packages).Handle(
            new BookSessionCommand(Gym, Coach, Member, Monday, TimeOnly.Parse(time), 60, "personaltraining", "Legs", packageId),
            CancellationToken.None);

    private Session CoachAlreadyHas(string time)
    {
        var session = Session.Create(
            new SessionParticipants(Gym, Coach, Guid.NewGuid()),
            new SessionSchedule(Monday, TimeOnly.Parse(time), 60),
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
        var result = await Book("18:00");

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
        _packages.GetBookableSessionsAsync(Member, Gym, Arg.Any<CancellationToken>()).Returns(bookable);

        await ShouldBeRefused(Book("18:00"), "SESSION_PACKAGE.NO_CAPACITY");
    }

    [Fact]
    public async Task An_expired_or_unknown_package_books_nothing()
    {
        var expired = Guid.NewGuid();
        var unknown = Guid.NewGuid();
        _packages.GetPackageStatusAsync(expired, Arg.Any<CancellationToken>()).Returns(new SessionPackageStatusDto(expired, Member, "Expired", null));
        _packages.GetPackageStatusAsync(unknown, Arg.Any<CancellationToken>()).Returns((SessionPackageStatusDto?)null);

        await ShouldBeRefused(Book("18:00", expired), "SESSION_PACKAGE.EXPIRED");
        await ShouldBeRefused(Book("18:00", unknown), "SESSION_PACKAGE.NOT_FOUND");
    }

    // Packages are marked expired by a daily job; until it runs, the date itself decides.
    [Theory]
    [InlineData(-1, false)]
    [InlineData(1, true)]
    public async Task A_package_past_its_date_books_nothing_even_before_it_is_marked_expired(int daysLeft, bool books)
    {
        var package = Guid.NewGuid();
        _packages.GetPackageStatusAsync(package, Arg.Any<CancellationToken>())
            .Returns(new SessionPackageStatusDto(package, Member, "Active", DateTime.UtcNow.AddDays(daysLeft)));

        (await Book("18:00", package)).IsSuccess.Should().Be(books);
    }

    // 18:00 to 19:00, then the coach's 15-minute break: free again at 19:15, and the last start
    // that still leaves the break before 18:00 is 16:45.
    [Theory]
    [InlineData("18:00", true)]
    [InlineData("19:00", true)]
    [InlineData("19:14", true)]
    [InlineData("19:15", false)]
    [InlineData("16:46", true)]
    [InlineData("16:45", false)]
    public async Task A_booked_hour_and_the_break_around_it_are_taken(string time, bool taken)
    {
        CoachAlreadyHas("18:00");

        var result = await Book(time);

        result.IsFailure.Should().Be(taken);
        if (taken)
            result.Error.Should().Be(SchedulingErrors.SessionAlreadyBooked);
    }

    // The last session of the night ends (with its break) after midnight. The end used to wrap round
    // to 00:10, "before" every other time, so the same hour could be booked by a second member.
    [Theory]
    [InlineData("22:55")]
    [InlineData("22:30")]
    [InlineData("21:45")]
    public async Task The_last_session_of_the_night_cannot_be_booked_twice(string time)
    {
        CoachAlreadyHas("22:55");

        await ShouldBeRefused(Book(time), SchedulingErrors.SessionAlreadyBooked.Code);
    }

    [Fact]
    public async Task A_cancelled_session_frees_its_time()
    {
        CoachAlreadyHas("18:00").Cancel(new SessionCancellation("Sick", Member, false));

        (await Book("18:00")).IsSuccess.Should().BeTrue();
    }

    // 23:30 + 1 hour is 00:30, after the coach has gone home at 23:59; it used to read as "00:30 is
    // before 23:59" and was accepted.
    [Theory]
    [InlineData("09:59")]
    [InlineData("23:00")]
    [InlineData("23:30")]
    public async Task A_session_that_does_not_fit_the_coachs_hours_is_refused(string time) =>
        await ShouldBeRefused(Book(time), SchedulingErrors.SlotNotAvailable.Code);

    [Fact]
    public async Task A_day_the_coach_blocked_cannot_be_booked()
    {
        _availability.BlockDate(Monday, "Travel");

        await ShouldBeRefused(Book("18:00"), SchedulingErrors.SlotNotAvailable.Code);
    }
}
