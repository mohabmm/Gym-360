using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Nutrition.Application.Abstractions;
using GymApp.Modules.Nutrition.Application.Commands.LogWater;
using GymApp.Modules.Nutrition.Application.Commands.SetWaterTarget;
using GymApp.Modules.Nutrition.Application.DTOs;
using GymApp.Modules.Nutrition.Application.Queries.GetWaterLog;
using GymApp.Modules.Nutrition.Domain.Entities;
using GymApp.Modules.Nutrition.Domain.Repositories;
using GymApp.Modules.Nutrition.Domain.ValueObjects;

namespace GymApp.Tests.Application.Nutrition;

/// <summary>The member's water for a day: what he drank and the goal he set.</summary>
public sealed class WaterTests
{
    private static readonly DateOnly Day = new(2026, 12, 27);

    private readonly Guid _member = Guid.NewGuid();
    private readonly Guid _gym = Guid.NewGuid();
    private readonly IWaterLogRepository _logs = Substitute.For<IWaterLogRepository>();
    private readonly INutritionUnitOfWork _unitOfWork = Substitute.For<INutritionUnitOfWork>();
    private readonly IGymPlanService _plan = Substitute.For<IGymPlanService>();

    private WaterLog DayHas(int drunk)
    {
        var log = WaterLog.Create(_member, _gym, Day);
        log.AddEntry(drunk);
        _logs.GetByUserAndDateAsync(_member, _gym, Day, Arg.Any<CancellationToken>()).Returns(log);
        return log;
    }

    private Task SetGoal(int ml) => new SetWaterTargetCommandHandler(_logs, _unitOfWork).Handle(new SetWaterTargetCommand(_member, _gym, Day, ml), default);

    private async Task<WaterLogResponse> See() =>
        (await new GetWaterLogQueryHandler(_logs).Handle(new GetWaterLogQuery(_member, _gym, Day), default)).Value;

    [Fact]
    public async Task A_new_goal_keeps_what_was_drunk()
    {
        DayHas(drunk: 750);

        await SetGoal(3000);

        var day = await See();
        (day.TotalMl, day.TargetMl).Should().Be((750, 3000));
        await _logs.DidNotReceiveWithAnyArgs().AddAsync(default!, default);
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task A_goal_set_before_the_first_glass_is_kept()
    {
        await SetGoal(3000);

        await _logs.Received(1).AddAsync(Arg.Is<WaterLog>(l => l.UserId == _member && l.Date == Day && l.TargetMl == 3000 && l.TotalMl == 0), Arg.Any<CancellationToken>());
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task A_day_with_no_water_yet_shows_zero_of_two_litres()
    {
        var day = await See();

        (day.TotalMl, day.TargetMl).Should().Be((0, 2000));
        day.Entries.Should().BeEmpty();
    }

    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public async Task Water_is_logged_only_where_the_gym_has_nutrition(bool on)
    {
        _plan.IsFeatureEnabledAsync(_gym, "nutrition_tracking", Arg.Any<CancellationToken>()).Returns(on);
        var glass = new WaterIntake(_member, _gym, Day, 250);
        _logs.UpsertAndAppendEntryAsync(glass, Arg.Any<CancellationToken>()).Returns(WaterLog.Create(_member, _gym, Day));

        var result = await new LogWaterCommandHandler(_logs, _plan).Handle(new LogWaterCommand(_member, _gym, Day, 250), default);

        result.IsSuccess.Should().Be(on);
        await _logs.Received(on ? 1 : 0).UpsertAndAppendEntryAsync(glass, Arg.Any<CancellationToken>());
    }
}
