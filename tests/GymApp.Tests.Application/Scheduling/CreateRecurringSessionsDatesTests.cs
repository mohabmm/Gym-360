using GymApp.Common.Application.Abstractions;
using GymApp.Common.Domain;
using GymApp.Modules.Scheduling.Application.Abstractions;
using GymApp.Modules.Scheduling.Application.Commands.CreateRecurringSessions;
using GymApp.Modules.Scheduling.Application.Contracts;
using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.Enums;
using GymApp.Modules.Scheduling.Domain.Repositories;
using GymApp.Modules.Scheduling.Domain.ValueObjects;

namespace GymApp.Tests.Application.Scheduling;

/// <summary>
/// "Every Monday at 18:00 for four weeks", asked for on Sunday 20 December 2026: across the new
/// year, skipping days the coach is off or already busy.
/// </summary>
public sealed class CreateRecurringSessionsDatesTests
{
    private static readonly Guid Gym = Guid.NewGuid();
    private static readonly Guid Coach = Guid.NewGuid();
    private static readonly Guid Member = Guid.NewGuid();

    private readonly ISessionRepository _sessions = Substitute.For<ISessionRepository>();
    private readonly ITrainerAvailabilityRepository _availabilities = Substitute.For<ITrainerAvailabilityRepository>();
    private readonly IDateTimeProvider _clock = Substitute.For<IDateTimeProvider>();
    private readonly ISchedulingUnitOfWork _unitOfWork = Substitute.For<ISchedulingUnitOfWork>();
    private readonly ISessionPackageService _packages = Substitute.For<ISessionPackageService>();
    private readonly TrainerAvailability _availability = TrainerAvailability.Create(Coach, Gym);
    private readonly List<Session> _booked = [];

    public CreateRecurringSessionsDatesTests()
    {
        _availability.AddSlot(DayOfWeek.Monday, new TimeOnly(10, 0), new TimeOnly(22, 0));
        _availabilities.GetByTrainerAndGymAsync(Coach, Gym, Arg.Any<CancellationToken>()).Returns(_availability);
        _packages.GetRemainingWithTrainerAsync(new SessionParticipants(Gym, Coach, Member), Arg.Any<CancellationToken>()).Returns(10);
        _sessions.GetByDateAndTrainerAsync(Coach, Arg.Any<DateOnly>(), Arg.Any<CancellationToken>()).Returns([]);
        _sessions.AddAsync(Arg.Do<Session>(_booked.Add), Arg.Any<CancellationToken>());
        _clock.UtcNow.Returns(new DateTime(2026, 12, 20, 12, 0, 0, DateTimeKind.Utc));
    }

    private static readonly CreateRecurringSessionsCommand FourMondays =
        new(Gym, Coach, Member, DayOfWeek.Monday, new TimeOnly(18, 0), 60, "personaltraining", 4);

    private Task<Result<List<Guid>>> Book(CreateRecurringSessionsCommand request) =>
        new CreateRecurringSessionsCommandHandler(_sessions, _availabilities, _clock, _unitOfWork, _packages).Handle(request, default);

    private Task<Result<List<Guid>>> BookMondays(int weeks) => Book(FourMondays with { WeeksAhead = weeks });

    private static DateOnly[] Days(params string[] days) => days.Select(d => DateOnly.Parse(d)).ToArray();

    [Fact]
    public async Task Four_Mondays_are_booked_across_the_new_year_and_saved()
    {
        var result = await BookMondays(4);

        _booked.Select(s => s.ScheduledDate).Should().Equal(Days("2026-12-21", "2026-12-28", "2027-01-04", "2027-01-11"));
        _booked.Should().AllSatisfy(s => s.Should().BeEquivalentTo(new
        {
            GymId = Gym, TrainerId = Coach, MemberId = Member, ScheduledTime = new TimeOnly(18, 0), DurationMinutes = 60,
            IsRecurring = true, SessionType = SessionType.PersonalTraining,
        }));
        result.Value.Should().Equal(_booked.Select(s => s.Id));
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    // Asked for on a Monday (00:30 in Cairo, still Sunday in UTC): starts the Monday after.
    [Fact]
    public async Task Asked_on_the_same_weekday_it_starts_next_week()
    {
        _clock.UtcNow.Returns(new DateTime(2026, 12, 20, 22, 30, 0, DateTimeKind.Utc));

        await BookMondays(1);

        _booked.Single().ScheduledDate.Should().Be(new DateOnly(2026, 12, 28));
    }

    [Fact]
    public async Task Days_off_and_clashes_are_skipped_and_the_rest_is_booked()
    {
        _availability.BlockDate(new DateOnly(2026, 12, 28), "Travel");
        var clash = Session.Create(
            new SessionParticipants(Gym, Coach, Guid.NewGuid()),
            new SessionSchedule(new DateOnly(2027, 1, 4), new TimeOnly(17, 0), 60),
            SessionType.PersonalTraining);
        _sessions.GetByDateAndTrainerAsync(Coach, clash.ScheduledDate, Arg.Any<CancellationToken>()).Returns([clash]);

        await BookMondays(4);

        _booked.Select(s => s.ScheduledDate).Should().Equal(Days("2026-12-21", "2027-01-11"));
    }

    [Fact]
    public async Task At_most_twelve_weeks_are_booked()
    {
        await BookMondays(30);

        _booked.Should().HaveCount(12);
    }

    [Theory]
    [InlineData("21:30", DayOfWeek.Monday)]
    [InlineData("18:00", DayOfWeek.Friday)]
    public async Task Outside_the_coachs_hours_nothing_is_booked(string time, DayOfWeek day)
    {
        (await Book(FourMondays with { Time = TimeOnly.Parse(time), DayOfWeek = day })).Error.Code.Should().Be("Scheduling.SlotNotAvailable");

        _booked.Should().BeEmpty();
    }

    [Theory]
    [InlineData("99")]
    [InlineData("Swimming")]
    public async Task An_unknown_kind_of_session_books_nothing(string kind)
    {
        (await Book(FourMondays with { SessionType = kind })).Error.Code.Should().Be("Scheduling.InvalidSessionType");

        _booked.Should().BeEmpty();
    }
}
