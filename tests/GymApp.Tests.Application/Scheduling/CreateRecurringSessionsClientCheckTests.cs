using GymApp.Common.Application.Abstractions;
using GymApp.Modules.Scheduling.Application.Abstractions;
using GymApp.Modules.Scheduling.Application.Commands.CreateRecurringSessions;
using GymApp.Modules.Scheduling.Application.Contracts;
using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.Errors;
using GymApp.Modules.Scheduling.Domain.Repositories;
using GymApp.Modules.Scheduling.Domain.ValueObjects;

namespace GymApp.Tests.Application.Scheduling;

/// <summary>
/// POST /scheduling/sessions/recurring: a coach books only for their own client (an active
/// package with them). Before, any member id of the gym was accepted. Which dates are booked:
/// <see cref="CreateRecurringSessionsDatesTests"/>.
/// </summary>
public class CreateRecurringSessionsClientCheckTests
{
    private static readonly Guid Gym = Guid.NewGuid();
    private static readonly Guid Coach = Guid.NewGuid();
    private static readonly Guid Member = Guid.NewGuid();

    private readonly ISessionRepository _sessions = Substitute.For<ISessionRepository>();
    private readonly ITrainerAvailabilityRepository _availability = Substitute.For<ITrainerAvailabilityRepository>();
    private readonly IDateTimeProvider _clock = Substitute.For<IDateTimeProvider>();
    private readonly ISchedulingUnitOfWork _unitOfWork = Substitute.For<ISchedulingUnitOfWork>();
    private readonly ISessionPackageService _packages = Substitute.For<ISessionPackageService>();

    private Task<GymApp.Common.Domain.Result<List<Guid>>> Book() =>
        new CreateRecurringSessionsCommandHandler(_sessions, _availability, _clock, _unitOfWork, _packages).Handle(
            new CreateRecurringSessionsCommand(Gym, Coach, Member, DayOfWeek.Monday, new TimeOnly(18, 0), 60, "PersonalTraining", 4),
            CancellationToken.None);

    private void MemberHasActivePackageWithCoach(int? remaining) =>
        _packages.GetRemainingWithTrainerAsync(new SessionParticipants(Gym, Coach, Member), Arg.Any<CancellationToken>()).Returns(remaining);

    [Fact]
    public async Task Another_coachs_member_is_refused_and_nothing_is_booked()
    {
        MemberHasActivePackageWithCoach(null);

        var result = await Book();

        result.IsFailure.Should().BeTrue();
        result.Error.Should().Be(SchedulingErrors.ClientNotAssignedToTrainer);
        await _sessions.DidNotReceiveWithAnyArgs().AddAsync(default!, default);
        await _unitOfWork.DidNotReceiveWithAnyArgs().SaveChangesAsync(default);
    }

    [Fact]
    public async Task Own_client_gets_past_the_check()
    {
        MemberHasActivePackageWithCoach(5);

        var result = await Book();

        // The coach in this fixture has no availability set up: reaching that answer shows the
        // client check let the request through.
        result.Error.Should().NotBe(SchedulingErrors.ClientNotAssignedToTrainer);
        result.Error.Should().Be(SchedulingErrors.AvailabilityNotFoundForTrainer(Coach));
    }
}
