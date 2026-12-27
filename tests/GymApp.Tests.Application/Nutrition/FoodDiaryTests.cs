using GymApp.Common.Domain;
using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Nutrition.Application.Abstractions;
using GymApp.Modules.Nutrition.Application.Commands.DeleteFoodItem;
using GymApp.Modules.Nutrition.Application.Commands.LogFood;
using GymApp.Modules.Nutrition.Application.DTOs;
using GymApp.Modules.Nutrition.Application.Queries.GetClientFoodLog;
using GymApp.Modules.Nutrition.Application.Queries.GetFoodLogSummary;
using GymApp.Modules.Nutrition.Domain.Entities;
using GymApp.Modules.Nutrition.Domain.Repositories;
using GymApp.Modules.Nutrition.Domain.ValueObjects;

namespace GymApp.Tests.Application.Nutrition;

/// <summary>What a member writes down that he ate, who may change it and which coach may read it.</summary>
public sealed class FoodDiaryTests
{
    private static readonly DateOnly Day = new(2026, 12, 31);
    private static readonly FoodItemDto Eggs = new("Eggs", 3, "piece", 210, 18, 1, 15);
    private static readonly FoodItemDto Bread = new("Bread", 1, "loaf", 300, 9, 60, 2);

    private readonly Guid _member = Guid.NewGuid();
    private readonly Guid _gym = Guid.NewGuid();
    private readonly IFoodLogRepository _logs = Substitute.For<IFoodLogRepository>();
    private readonly INutritionUnitOfWork _unitOfWork = Substitute.For<INutritionUnitOfWork>();
    private readonly IGymPlanService _plan = Substitute.For<IGymPlanService>();
    private readonly FoodLog _today;

    public FoodDiaryTests()
    {
        _today = FoodLog.Create(_member, _gym, Day);
        _plan.IsFeatureEnabledAsync(_gym, "nutrition_tracking", Arg.Any<CancellationToken>()).Returns(true);
        _logs.GetByUserAndDateAsync(_member, _gym, Day, Arg.Any<CancellationToken>()).Returns(_today);
    }

    private Task<Result<Guid>> Log(string meal, params FoodItemDto[] foods) =>
        new LogFoodCommandHandler(_logs, _plan, _unitOfWork).Handle(new LogFoodCommand(_member, _gym, Day, meal, foods.ToList()), default);

    private Task<Result> Delete(Guid meal, int item, Guid by)
    {
        _logs.GetByMealIdAsync(meal, Arg.Any<CancellationToken>()).Returns(_today);
        return new DeleteFoodItemCommandHandler(_logs, _unitOfWork).Handle(new DeleteFoodItemCommand(by, meal, item), default);
    }

    [Fact]
    public async Task Meals_of_one_day_add_up_in_one_log()
    {
        await Log("breakfast", Eggs, Bread);
        await Log("Dinner", Eggs);

        _today.DailyTotals.TotalCalories.Should().Be(720m);
        _today.Meals.Should().HaveCount(2);
        await _logs.DidNotReceiveWithAnyArgs().AddAsync(default!, default);
        await _unitOfWork.Received(2).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task An_unknown_meal_or_a_gym_without_nutrition_saves_nothing()
    {
        (await Log("Brunch", Eggs)).Error.Code.Should().Be("Nutrition.InvalidMealType");
        (await Log("99", Eggs)).Error.Code.Should().Be("Nutrition.InvalidMealType");
        _plan.IsFeatureEnabledAsync(_gym, "nutrition_tracking", Arg.Any<CancellationToken>()).Returns(false);
        (await Log("Lunch", Eggs)).Error.Code.Should().Be("PLAN.FEATURE_NOT_AVAILABLE");

        _today.Meals.Should().BeEmpty();
        await _unitOfWork.DidNotReceiveWithAnyArgs().SaveChangesAsync(default);
    }

    [Fact]
    public async Task Deleting_one_food_takes_only_its_calories_and_only_by_its_owner()
    {
        var meal = (await Log("Breakfast", Eggs, Bread)).Value;

        (await Delete(meal, 0, by: Guid.NewGuid())).IsFailure.Should().BeTrue();
        _today.DailyTotals.TotalCalories.Should().Be(510m);

        (await Delete(meal, 0, by: _member)).IsSuccess.Should().BeTrue();
        _today.DailyTotals.TotalCalories.Should().Be(300m);
        await _unitOfWork.Received(2).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Only_the_members_own_coach_reads_his_food()
    {
        var coach = Guid.NewGuid();
        var assignments = Substitute.For<ITrainerAssignmentLookup>();
        assignments.GetClientsForTrainerAsync(coach, _gym, Arg.Any<CancellationToken>()).Returns(new List<Guid> { _member });
        assignments.GetClientsForTrainerAsync(Arg.Is<Guid>(id => id != coach), _gym, Arg.Any<CancellationToken>()).Returns(new List<Guid>());
        await Log("Breakfast", Eggs);

        Task<Result<FoodLogResponse>> ReadAs(Guid trainer) =>
            new GetClientFoodLogQueryHandler(_logs, assignments).Handle(new GetClientFoodLogQuery(trainer, _member, _gym, Day), default);

        (await ReadAs(coach)).Value.TotalCalories.Should().Be(210m);
        (await ReadAs(Guid.NewGuid())).IsFailure.Should().BeTrue();
    }

    // The average is over the days he wrote something, not over the whole range.
    [Fact]
    public async Task The_summary_averages_the_days_logged()
    {
        var other = FoodLog.Create(_member, _gym, Day.AddDays(-3));
        other.AddMeal(Modules.Nutrition.Domain.Enums.MealType.Lunch, [new FoodItem { Name = "Rice", Quantity = 1, Unit = "plate", Calories = 390, Protein = 8, Carbs = 80, Fat = 2 }]);
        await Log("Breakfast", Eggs);
        _logs.GetByUserAsync(_member, _gym, new DateRange(Day.AddDays(-6), Day), Arg.Any<CancellationToken>()).Returns([other, _today]);

        var week = (await new GetFoodLogSummaryQueryHandler(_logs)
            .Handle(new GetFoodLogSummaryQuery(_member, _gym, Day.AddDays(-6), Day), default)).Value;

        week.TotalDays.Should().Be(2);
        week.AverageCalories.Should().Be(300m);
        week.AverageProtein.Should().Be(13m);
    }
}
