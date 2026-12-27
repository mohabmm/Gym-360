using GymApp.Common.Domain;
using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Nutrition.Application.Abstractions;
using GymApp.Modules.Nutrition.Application.Diets;
using GymApp.Modules.Nutrition.Domain.Entities;
using GymApp.Modules.Nutrition.Domain.Enums;
using GymApp.Modules.Nutrition.Domain.Repositories;
using GymApp.Modules.Nutrition.Domain.ValueObjects;

namespace GymApp.Tests.Application.Nutrition;

/// <summary>The member ticks today's meals: the ones of this weekday, saved once per tick.</summary>
public sealed class TodayMealTicksTests
{
    private static readonly DateOnly Today = DietCalendar.Today();

    private readonly GymClient _client = new(Guid.NewGuid(), Guid.NewGuid());
    private readonly IFoodLogRepository _logs = Substitute.For<IFoodLogRepository>();
    private readonly INutritionUnitOfWork _unitOfWork = Substitute.For<INutritionUnitOfWork>();
    private readonly FoodLog _log;
    private readonly MealPlan _plan;
    private readonly MemberDietHandler _sut;

    public TodayMealTicksTests()
    {
        var features = Substitute.For<IGymPlanService>();
        features.IsFeatureEnabledAsync(_client.GymId, "nutrition_tracking", Arg.Any<CancellationToken>()).Returns(true);
        _plan = MealPlan.Create(Guid.NewGuid(), _client.GymId,
            new MealPlanDetails { Name = "خطة", DailyCalorieTarget = 0, MacroTargets = new MacroTargets(0, 0, 0) }, isTemplate: false);
        var plans = Substitute.For<IMealPlanRepository>();
        plans.GetCurrentForClientAsync(_client, Arg.Any<CancellationToken>()).Returns(_plan);
        _log = FoodLog.Create(_client.ClientId, _client.GymId, Today);
        _logs.GetByUserAndDateAsync(_client.ClientId, _client.GymId, Today, Arg.Any<CancellationToken>()).Returns(_log);
        _sut = new MemberDietHandler(new DietAccess(features, Substitute.For<ITrainerAssignmentLookup>()), plans, _logs, _unitOfWork);
    }

    private static List<FoodItem> Foods(params string[] names) => names.Select(n => new FoodItem { Name = n, Quantity = 1 }).ToList();

    private void Plan(DateOnly date, params string[] foods) =>
        _plan.AddDay(MealPlanDay.Create(_plan.Id, date.DayOfWeek, [new PlannedMeal { MealType = MealType.Lunch, Name = foods[0], FoodItems = Foods(foods) }]));

    private Task<Result<TodayMealsDto>> Tick(int index) =>
        _sut.Handle(new CompleteTodayMealCommand(_client.ClientId, _client.GymId, new TodayMealRef(index), Alternative: false), default);

    private Task<Result<TodayMealsDto>> Undo(int index) =>
        _sut.Handle(new UndoTodayMealCommand(_client.ClientId, _client.GymId, new TodayMealRef(index)), default);

    private async Task<TodayMealsDto> See() =>
        (await _sut.Handle(new GetTodayMealsQuery(_client.ClientId, _client.GymId), default)).Value!;

    private Task Saved(int times) => _unitOfWork.Received(times).SaveChangesAsync(Arg.Any<CancellationToken>());

    [Fact]
    public async Task The_meals_are_those_of_this_weekday()
    {
        Plan(Today.AddDays(-1), "فول");
        Plan(Today, "رز");
        Plan(Today.AddDays(1), "مكرونة");

        (await See()).Meals.Select(m => m.Meal.Name).Should().Equal("رز");
    }

    [Fact]
    public async Task A_day_the_coach_left_out_has_no_meals_and_nothing_to_tick()
    {
        Plan(Today.AddDays(1), "مكرونة");

        (await See()).Meals.Should().BeEmpty();
        (await Tick(0)).Error.Should().Be(Modules.Nutrition.Domain.Diet.DietErrors.MealNotFound);
        await Saved(0);
    }

    [Fact]
    public async Task A_tick_is_saved_and_a_second_tap_logs_nothing_more()
    {
        Plan(Today, "رز");

        await Tick(0);
        await Tick(0);

        _log.Meals.Should().ContainSingle();
        await Saved(1);
    }

    [Fact]
    public async Task Taking_a_tick_back_is_saved_and_with_no_tick_there_is_nothing_to_save()
    {
        Plan(Today, "رز");
        await Tick(0);

        await Undo(0);
        await Undo(0);

        _log.Meals.Should().BeEmpty();
        await Saved(2);
    }

    [Theory]
    [InlineData(-1)]
    [InlineData(1)]
    public async Task A_meal_that_is_not_in_today_is_refused(int index)
    {
        Plan(Today, "رز");

        (await Tick(index)).IsFailure.Should().BeTrue();
        (await Undo(index)).IsFailure.Should().BeTrue();
        _log.Meals.Should().BeEmpty();
    }

    // More than half of the foods must be the same: one of two is another meal.
    [Theory]
    [InlineData(false, "رز", "سمك")]
    [InlineData(true, "رز", "فراخ", "خيار")]
    [InlineData(false, "رز", "سمك", "خيار", "زيتون")]
    public async Task A_meal_the_coach_changed_stays_ticked_when_most_of_it_is_the_same(bool ticked, params string[] now)
    {
        _log.AddMeal(MealType.Lunch, Foods("رز", "فراخ"));
        Plan(Today, now);

        (await See()).Meals.Single().Done.Should().Be(ticked);
    }
}
