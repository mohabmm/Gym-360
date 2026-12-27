using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Nutrition.Application.Abstractions;
using GymApp.Modules.Nutrition.Application.Diets;
using GymApp.Modules.Nutrition.Application.DTOs;
using GymApp.Modules.Nutrition.Domain.Entities;
using GymApp.Modules.Nutrition.Domain.Enums;
using GymApp.Modules.Nutrition.Domain.Repositories;
using GymApp.Modules.Nutrition.Domain.ValueObjects;
using GymApp.Modules.Nutrition.IntegrationEvents;

namespace GymApp.Tests.Application.Nutrition;

/// <summary>
/// A diet the coach writes meal by meal, the member's ticks on it (once each, and back), and the
/// coach's week: a changed plan never rewrites the days before it.
/// </summary>
public class WrittenDietTests
{
    private static readonly DateOnly Today = DietCalendar.Today();

    private readonly IGymPlanService _features = Substitute.For<IGymPlanService>();
    private readonly ITrainerAssignmentLookup _assignments = Substitute.For<ITrainerAssignmentLookup>();
    private readonly IMealPlanRepository _plans = Substitute.For<IMealPlanRepository>();
    private readonly IFoodLogRepository _logs = Substitute.For<IFoodLogRepository>();
    private readonly IIntegrationEventPublisher _events = Substitute.For<IIntegrationEventPublisher>();
    private readonly INutritionUnitOfWork _unitOfWork = Substitute.For<INutritionUnitOfWork>();

    private readonly DietCoach _coach = new(Guid.NewGuid(), Guid.NewGuid());
    private readonly Guid _client = Guid.NewGuid();
    private readonly WriteDietCommandHandler _write;
    private readonly MemberDietHandler _member;

    public WrittenDietTests()
    {
        _features.IsFeatureEnabledAsync(Arg.Any<Guid>(), Arg.Any<string>(), Arg.Any<CancellationToken>()).Returns(true);
        _assignments.GetClientsForTrainerAsync(_coach.TrainerId, _coach.GymId, Arg.Any<CancellationToken>()).Returns(new[] { _client });
        var access = new DietAccess(_features, _assignments);
        _write = new WriteDietCommandHandler(access, new DietGiver(_plans, _events, _unitOfWork));
        _member = new MemberDietHandler(access, _plans, _logs, _unitOfWork);
    }

    [Fact]
    public async Task Meal_totals_are_added_up_and_a_typed_line_keeps_its_words()
    {
        var plan = (await WriteAsync(Diet(Lunch(Rice(195), Typed("سلطة من غير زيت"))))).Value;

        var meal = plan.Days.Single(d => d.DayOfWeek == Today.DayOfWeek).PlannedMeals.Single();
        meal.TotalCalories.Should().Be(195);
        meal.FoodItems.Select(f => f.Name).Should().Equal("رز مطبوخ (Cooked rice)", "سلطة من غير زيت");
        meal.Note.Should().Be("بعد التمرين");
        plan.DailyCalorieTarget.Should().Be(0, "the coach set no target");
    }

    [Fact]
    public async Task The_coachs_target_is_kept_and_a_meal_without_swaps_offers_none()
    {
        var plan = await GivenAsync(Diet(Lunch(Rice(195))) with { Target = new DietTargetInput(1800, 150, 160, 60) });

        (plan.DailyCalorieTarget, plan.MacroTargets, plan.IsTemplate).Should().Be((1800, new MacroTargets(150, 160, 60), false));
        plan.Days.Should().OnlyContain(d => d.Alternatives.Count == 0);
    }

    [Fact]
    public async Task A_meal_without_a_swap_keeps_the_next_swap_in_its_place()
    {
        var withSwap = Lunch(Rice(195)) with { Swap = new WrittenSwapInput("مكرونة", null, new List<FoodItemDto> { Typed("مكرونة") }) };
        var plan = await GivenAsync(Diet(Lunch(Typed("فول")), withSwap));

        var meals = (await TodayAsync()).Meals;

        meals[0].Alternative.Should().BeNull();
        meals[1].Alternative!.Name.Should().Be("مكرونة");
        plan.Days[0].Alternatives.Should().HaveCount(2);
    }

    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public async Task The_member_is_told_and_hears_the_difference_between_a_new_plan_and_an_edit(bool isEdit)
    {
        await WriteAsync(Diet(Lunch(Rice(195))) with { IsEdit = isEdit });

        _events.Received(1).Enqueue(Arg.Is<MealPlanAssignedIntegrationEvent>(e => e.MemberId == _client && e.IsEdit == isEdit));
    }

    [Fact]
    public async Task Another_coachs_client_is_refused()
    {
        var result = await _write.Handle(new WriteDietCommand(_coach, Guid.NewGuid(), Diet(Lunch(Rice(195)))), default);

        result.Error.Code.Should().Be("Nutrition.Diet.Forbidden");
        await _plans.DidNotReceive().AddAsync(Arg.Any<MealPlan>(), Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Two_identical_snacks_need_two_ticks()
    {
        await GivenAsync(Diet(Snack(), Snack()));
        LogIsKept();

        (await TickAsync(0)).Meals.Select(m => m.Done).Should().Equal(true, false);
        (await TickAsync(1)).Meals.Select(m => m.Done).Should().Equal(true, true);
    }

    [Fact]
    public async Task A_tick_by_mistake_is_taken_back_with_its_calories()
    {
        await GivenAsync(Diet(Lunch(Rice(195))));
        LogIsKept();
        (await TickAsync(0)).EatenCalories.Should().Be(195);

        var undone = (await _member.Handle(new UndoTodayMealCommand(_client, _coach.GymId, new TodayMealRef(0)), default)).Value;

        undone.Meals.Single().Done.Should().BeFalse();
        undone.EatenCalories.Should().Be(0);
    }

    [Fact]
    public async Task A_tap_on_a_plan_the_coach_changed_meanwhile_logs_nothing()
    {
        await GivenAsync(Diet(Lunch(Rice(195))));

        var stale = new CompleteTodayMealCommand(_client, _coach.GymId, new TodayMealRef(0, Guid.NewGuid()), Alternative: false);
        var result = await _member.Handle(stale, default);

        result.Error.Code.Should().Be("Nutrition.Diet.Conflict");
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task A_meal_already_eaten_stays_ticked_when_the_coach_takes_a_food_out_of_it()
    {
        await GivenAsync(Diet(Lunch(Rice(195), Typed("سلطة"), Typed("خيار"))));
        LogIsKept();
        await TickAsync(0);

        await GivenAsync(Diet(Lunch(Rice(195), Typed("سلطة"))));
        (await TodayAsync()).Meals.Single().Done.Should().BeTrue();

        await GivenAsync(Diet(Lunch(Typed("مكرونة"), Typed("سلطة"))));
        (await TodayAsync()).Meals.Single().Done.Should().BeFalse("it is another meal now");
    }

    [Fact]
    public async Task Today_says_which_was_eaten_the_meal_or_its_swap()
    {
        var withSwap = Snack() with { Swap = new WrittenSwapInput("موز", null, new List<FoodItemDto> { Typed("موز") }) };
        await GivenAsync(Diet(withSwap, Lunch(Rice(195)) with { Swap = withSwap.Swap }));
        LogIsKept();
        (await TodayAsync()).Meals.Should().OnlyContain(m => !m.AteAlternative, "nothing is eaten yet");

        await TickAsync(0, alternative: true);
        await TickAsync(1);

        (await TodayAsync()).Meals.Select(m => (m.Done, m.AteAlternative)).Should().Equal((true, true), (true, false));
    }

    [Fact]
    public async Task A_meal_that_is_also_the_swap_of_another_ticks_itself()
    {
        var first = Snack() with { Foods = new List<FoodItemDto> { Typed("موز") }, Swap = new WrittenSwapInput("بلح", null, new List<FoodItemDto> { Typed("بلح") }) };
        await GivenAsync(Diet(first, Snack() with { Foods = new List<FoodItemDto> { Typed("بلح") } }));
        LogIsKept();

        (await TickAsync(1)).Meals.Select(m => m.Done).Should().Equal(false, true);
    }

    [Fact]
    public async Task Days_before_the_first_plan_ask_for_nothing_and_a_new_plan_keeps_the_ticks_of_the_old_one()
    {
        var old = Build(new Food("فول", DaysAgo: 3));
        var current = Build(new Food("بيض", DaysAgo: 0));
        WeekIs(new[] { old, current }, LogOf(new Food("فول", DaysAgo: 1)));

        var week = (await _member.Handle(new GetClientDietQuery(_coach, _client), default)).Value.LastWeek;

        week.Select(d => d.MealsPlanned).Should().Equal(0, 0, 0, 1, 1, 1, 1);
        week.Select(d => d.MealsDone).Should().Equal(0, 0, 0, 0, 0, 1, 0);
    }

    [Fact]
    public async Task A_plan_changed_in_the_evening_keeps_what_was_ticked_that_day()
    {
        var morning = Build(new Food("فول", DaysAgo: 3));
        var evening = Build(new Food("بيض", DaysAgo: 2));
        WeekIs(new[] { morning, evening }, LogOf(new Food("فول", DaysAgo: 2)));

        var week = (await _member.Handle(new GetClientDietQuery(_coach, _client), default)).Value.LastWeek;

        week.Select(d => d.MealsDone).Should().Equal(0, 0, 0, 0, 1, 0, 0);
        week.Select(d => d.MealsPlanned).Should().Equal(0, 0, 0, 1, 1, 1, 1);
    }

    [Fact]
    public async Task A_swap_with_the_meals_own_foods_is_not_offered()
    {
        var same = Snack() with { Swap = new WrittenSwapInput("زبادي", null, new List<FoodItemDto> { Typed("زبادي") }) };
        await GivenAsync(Diet(same));

        (await TodayAsync()).Meals.Single().Alternative.Should().BeNull();
    }

    [Theory]
    [InlineData("Brunch", "رز", 1)]
    [InlineData("Lunch", "", 1)]
    [InlineData("Lunch", "رز", 0)]
    public void A_wrong_meal_is_refused(string mealType, string food, decimal quantity)
    {
        var meal = new WrittenMealInput(mealType, "الغدا", null, new List<FoodItemDto> { new(food, quantity, "", 0, 0, 0, 0) });

        Validate(Diet(meal)).Should().BeFalse();
    }

    [Fact]
    public void An_empty_plan_a_repeated_day_and_a_tiny_target_are_refused()
    {
        var good = Diet(Lunch(Rice(195)));

        Validate(good).Should().BeTrue();
        Validate(good with { Days = new List<WrittenDayInput>() }).Should().BeFalse();
        Validate(good with { Days = good.Days.Concat(good.Days).ToList() }).Should().BeFalse();
        Validate(good with { Target = new DietTargetInput(300, 0, 0, 0) }).Should().BeFalse();
        Validate(Diet(Lunch())).Should().BeFalse("a meal needs a food");
    }

    [Fact]
    public void Every_food_to_pick_from_is_arabic_first_unique_and_adds_up()
    {
        DietFoods.All.Should().HaveCountGreaterThan(50);
        DietFoods.All.Select(f => f.NameAr).Should().OnlyHaveUniqueItems();
        DietFoods.All.Should().OnlyContain(f => EnergyGap(f) <= Math.Max(12, f.Macros.Calories * 0.2m), "calories come from the macros");
    }

    // ------------------------------------------------------------------ helpers

    private static decimal EnergyGap(DietFood f) =>
        Math.Abs(f.Macros.Calories - (f.Macros.Protein * 4 + f.Macros.Carbs * 4 + f.Macros.Fat * 9));

    private static bool Validate(WrittenDietInput diet) =>
        new WriteDietCommandValidator().Validate(new WriteDietCommand(new DietCoach(Guid.NewGuid(), Guid.NewGuid()), Guid.NewGuid(), diet)).IsValid;

    private static FoodItemDto Rice(decimal kcal) => new("رز مطبوخ (Cooked rice)", 150, "g", kcal, 4, 43, 0.5m);

    private static FoodItemDto Typed(string text) => new(text, 1, "", 0, 0, 0, 0);

    private static WrittenMealInput Lunch(params FoodItemDto[] foods) => new("Lunch", "الغدا", "Lunch", foods.ToList(), Note: "بعد التمرين");

    private static WrittenMealInput Snack() => new("Snack", "سناك", null, new List<FoodItemDto> { Typed("زبادي") });

    private static WrittenDietInput Diet(params WrittenMealInput[] meals) =>
        new("خطة مهاب", null, null, Enum.GetValues<DayOfWeek>().Select(d => new WrittenDayInput(d, meals.ToList())).ToList());

    private Task<Result<MealPlanDetailDto>> WriteAsync(WrittenDietInput diet) =>
        _write.Handle(new WriteDietCommand(_coach, _client, diet), default);

    /// <summary>Writes the diet and makes it the client's current plan.</summary>
    private async Task<MealPlan> GivenAsync(WrittenDietInput diet)
    {
        MealPlan? saved = null;
        await _plans.AddAsync(Arg.Do<MealPlan>(p => saved = p), Arg.Any<CancellationToken>());
        (await WriteAsync(diet)).IsSuccess.Should().BeTrue();
        _plans.GetCurrentForClientAsync(new GymClient(_client, _coach.GymId), Arg.Any<CancellationToken>()).Returns(saved);
        return saved!;
    }

    /// <summary>The log the first tick makes is the one the next calls read.</summary>
    private void LogIsKept() =>
        _logs.When(l => l.AddAsync(Arg.Any<FoodLog>(), Arg.Any<CancellationToken>()))
            .Do(call => _logs.GetByUserAndDateAsync(_client, _coach.GymId, Today, Arg.Any<CancellationToken>()).Returns(call.Arg<FoodLog>()));

    /// <summary>The client's plans, oldest first (the last one is current), and the only day they logged.</summary>
    private void WeekIs(MealPlan[] plans, FoodLog log)
    {
        var client = new GymClient(_client, _coach.GymId);
        _plans.GetCurrentForClientAsync(client, Arg.Any<CancellationToken>()).Returns(plans[^1]);
        _plans.GetForClientSinceAsync(client, Arg.Any<DateTime>(), Arg.Any<CancellationToken>()).Returns(plans.ToList());
        _logs.GetByUserAsync(_client, _coach.GymId, Arg.Any<DateRange>(), Arg.Any<CancellationToken>()).Returns(new List<FoodLog> { log });
    }

    /// <summary>A food planned, or eaten, some days ago.</summary>
    private sealed record Food(string Name, int DaysAgo);

    private FoodLog LogOf(Food eaten)
    {
        var log = FoodLog.Create(_client, _coach.GymId, Today.AddDays(-eaten.DaysAgo));
        log.AddMeal(MealType.Lunch, new[] { new FoodItem { Name = eaten.Name, Quantity = 1 } });
        return log;
    }

    private async Task<TodayMealsDto> TodayAsync() => (await _member.Handle(new GetTodayMealsQuery(_client, _coach.GymId), default)).Value!;

    private async Task<TodayMealsDto> TickAsync(int index, bool alternative = false) =>
        (await _member.Handle(new CompleteTodayMealCommand(_client, _coach.GymId, new TodayMealRef(index), alternative), default)).Value;

    private MealPlan Build(Food given)
    {
        var plan = MealPlan.Create(_coach.TrainerId, _coach.GymId,
            new MealPlanDetails { Name = given.Name, DailyCalorieTarget = 0, MacroTargets = new MacroTargets(0, 0, 0) }, isTemplate: false);
        foreach (var day in Enum.GetValues<DayOfWeek>())
            plan.AddDay(MealPlanDay.Create(plan.Id, day, new[]
            {
                new PlannedMeal { MealType = MealType.Lunch, Name = given.Name, FoodItems = new[] { new FoodItem { Name = given.Name, Quantity = 1 } } }
            }));
        plan.AssignToClient(_client);
        typeof(MealPlan).GetProperty(nameof(MealPlan.CreatedAt))!.SetValue(plan, DateTime.UtcNow.AddDays(-given.DaysAgo));
        return plan;
    }
}
