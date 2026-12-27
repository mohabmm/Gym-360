using GymApp.Common.Domain;
using GymApp.Modules.Scheduling.Application.Abstractions;
using GymApp.Modules.Scheduling.Application.Commands.BlockDate;
using GymApp.Modules.Scheduling.Application.Commands.SetAvailability;
using GymApp.Modules.Scheduling.Application.Commands.UnblockDate;
using GymApp.Modules.Scheduling.Application.DTOs;
using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.Errors;
using GymApp.Modules.Scheduling.Domain.Repositories;

namespace GymApp.Tests.Application.Scheduling;

/// <summary>A coach sets the hours he works and the days he is away; members can book only what is left.</summary>
public sealed class CoachHoursCommandsTests
{
    private static readonly Guid Gym = Guid.NewGuid();
    private static readonly Guid Coach = Guid.NewGuid();
    private static readonly DateOnly Holiday = new(2027, 1, 7);
    private static readonly AvailabilitySlotDto SundayMorning = new(DayOfWeek.Sunday, new TimeOnly(9, 0), new TimeOnly(12, 0));

    private readonly ITrainerAvailabilityRepository _availabilities = Substitute.For<ITrainerAvailabilityRepository>();
    private readonly ISchedulingUnitOfWork _unitOfWork = Substitute.For<ISchedulingUnitOfWork>();
    private TrainerAvailability? _added;

    public CoachHoursCommandsTests() =>
        _availabilities.AddAsync(Arg.Do<TrainerAvailability>(a => _added = a), Arg.Any<CancellationToken>());

    private TrainerAvailability AlreadyWorks()
    {
        var existing = TrainerAvailability.Create(Coach, Gym);
        existing.AddSlot(DayOfWeek.Monday, new TimeOnly(16, 0), new TimeOnly(22, 0));
        _availabilities.GetByTrainerAndGymAsync(Coach, Gym, Arg.Any<CancellationToken>()).Returns(existing);
        return existing;
    }

    private Task<Result> SetHours(params AvailabilitySlotDto[] slots) =>
        new SetAvailabilityCommandHandler(_availabilities, _unitOfWork)
            .Handle(new SetAvailabilityCommand(Coach, Gym, 45, 10, slots.ToList()), CancellationToken.None);

    private Task<Result> Block() =>
        new BlockDateCommandHandler(_availabilities, _unitOfWork).Handle(new BlockDateCommand(Coach, Gym, Holiday, "Eid", AutoNotifyClients: false), CancellationToken.None);

    private Task<Result> Unblock() =>
        new UnblockDateCommandHandler(_availabilities, _unitOfWork).Handle(new UnblockDateCommand(Coach, Gym, Holiday), CancellationToken.None);

    private Task ShouldBeSaved() => _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());

    [Fact]
    public async Task First_hours_are_added()
    {
        (await SetHours(SundayMorning)).IsSuccess.Should().BeTrue();

        _added.Should().BeEquivalentTo(new { TrainerId = Coach, GymId = Gym, SessionDurationMinutes = 45, BufferMinutes = 10 });
        _added!.HasAvailableSlot(DayOfWeek.Sunday, new TimeOnly(9, 0)).Should().BeTrue();
        await ShouldBeSaved();
    }

    [Fact]
    public async Task New_hours_replace_the_old_ones()
    {
        var existing = AlreadyWorks();

        await SetHours(SundayMorning);

        existing.WeeklySlots.Should().ContainSingle().Which.DayOfWeek.Should().Be(DayOfWeek.Sunday);
        existing.SessionDurationMinutes.Should().Be(45);
        existing.BufferMinutes.Should().Be(10);
        _availabilities.Received(1).Update(existing);
        await ShouldBeSaved();
    }

    [Theory]
    [InlineData("11:00", "13:00", true)]
    [InlineData("12:00", "14:00", false)]
    public async Task Hours_that_overlap_on_the_same_day_are_refused(string from, string to, bool overlap)
    {
        AlreadyWorks();

        var result = await SetHours(SundayMorning, new(DayOfWeek.Sunday, TimeOnly.Parse(from), TimeOnly.Parse(to)));

        result.IsFailure.Should().Be(overlap);
        await _unitOfWork.Received(overlap ? 0 : 1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task A_day_off_is_saved_once_and_can_be_taken_back()
    {
        var existing = AlreadyWorks();

        (await Block()).IsSuccess.Should().BeTrue();
        existing.IsDateBlocked(Holiday).Should().BeTrue();
        existing.BlockedDates.Single().Reason.Should().Be("Eid");
        await ShouldBeSaved();

        (await Block()).Error.Should().Be(SchedulingErrors.DateAlreadyBlocked);

        (await Unblock()).IsSuccess.Should().BeTrue();
        existing.IsDateBlocked(Holiday).Should().BeFalse();
        await _unitOfWork.Received(2).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task A_coach_who_never_set_hours_can_still_block_a_day()
    {
        await Block();

        _added!.IsDateBlocked(Holiday).Should().BeTrue();
        await ShouldBeSaved();
    }
}
