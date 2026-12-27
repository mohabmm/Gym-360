using FluentValidation;
using GymApp.Modules.Nutrition.Application.Commands.CreateMealPlan;
using GymApp.Modules.Nutrition.Application.Commands.LogFood;
using GymApp.Modules.Nutrition.Application.Commands.LogWater;
using GymApp.Modules.Nutrition.Application.Commands.SetWaterTarget;
using GymApp.Modules.Nutrition.Application.Commands.UpdateMealPlan;
using GymApp.Modules.Nutrition.Application.DTOs;

namespace GymApp.Tests.Application.Validators;

/// <summary>
/// What the server refuses before it touches food, water or a meal plan. Each row changes one thing
/// in a good request; false means the person is told what is wrong and nothing is saved.
/// </summary>
public sealed class NutritionValidatorTests
{
    private static readonly Guid Id = Guid.NewGuid();
    private static readonly DateOnly Day = new(2026, 12, 27);
    private static readonly FoodItemDto Eggs = new("Eggs", 3, "piece", 210, 18, 1, 15);
    private static readonly PlannedMealDto Breakfast = new("Breakfast", "Eggs", null, [Eggs], 210, 18, 1, 15);

    private static void Check<T>(IValidator<T> validator, T command, bool accepted) =>
        validator.Validate(command).IsValid.Should().Be(accepted);

    private static readonly LogFoodCommand Meal = new(Id, Id, Day, "Lunch", [Eggs]);

    public static TheoryData<LogFoodCommand, bool> Meals => new()
    {
        { Meal, true },
        { Meal with { FoodItems = [Eggs with { Calories = 0, Protein = 0, Carbs = 0, Fat = 0 }] }, true },
        { Meal with { MealType = "" }, false },
        { Meal with { FoodItems = [] }, false },
        { Meal with { FoodItems = [Eggs with { Name = "" }] }, false },
        { Meal with { FoodItems = [Eggs with { Unit = "" }] }, false },
        { Meal with { FoodItems = [Eggs with { Quantity = 0 }] }, false },
        { Meal with { FoodItems = [Eggs with { Calories = -1 }] }, false },
        { Meal with { FoodItems = [Eggs with { Protein = -1 }] }, false },
        { Meal with { FoodItems = [Eggs with { Carbs = -1 }] }, false },
        { Meal with { FoodItems = [Eggs, Eggs with { Fat = -1 }] }, false },
    };

    [Theory]
    [MemberData(nameof(Meals))]
    public void Writing_down_a_meal(LogFoodCommand command, bool accepted) => Check(new LogFoodCommandValidator(), command, accepted);

    [Theory]
    [InlineData(1, true)]
    [InlineData(0, false)]
    [InlineData(-250, false)]
    public void Water_drunk_and_the_water_goal_are_above_zero(int ml, bool accepted)
    {
        Check(new LogWaterCommandValidator(), new LogWaterCommand(Id, Id, Day, ml), accepted);
        Check(new SetWaterTargetCommandValidator(), new SetWaterTargetCommand(Id, Id, Day, ml), accepted);
    }

    private static readonly CreateMealPlanCommand Plan =
        new(Id, Id, "Cut", null, 2000, new MacroTargetsDto(150, 200, 65), [new MealPlanDayDto(DayOfWeek.Saturday, [Breakfast])], false);

    private static CreateMealPlanCommand PlanOf(PlannedMealDto meal, List<PlannedMealDto>? swaps = null) =>
        Plan with { Days = [new MealPlanDayDto(DayOfWeek.Saturday, [meal], swaps)] };

    public static TheoryData<CreateMealPlanCommand, bool> Plans => new()
    {
        { Plan with { Name = new string('x', 200), Description = new string('x', 2000), DailyCalorieTarget = 1 }, true },
        { Plan with { MacroTargets = new MacroTargetsDto(0, 0, 0), Days = [] }, true }, // the coach's app makes a calorie target first, with no days
        { PlanOf(Breakfast, swaps: [Breakfast with { MealType = "snack" }]), true },
        { Plan with { Name = "" }, false },
        { Plan with { Name = new string('x', 201) }, false },
        { Plan with { Description = new string('x', 2001) }, false },
        { Plan with { DailyCalorieTarget = 0 }, false },
        { Plan with { MacroTargets = null! }, false },
        { Plan with { MacroTargets = new MacroTargetsDto(-1, 0, 0) }, false },
        { Plan with { MacroTargets = new MacroTargetsDto(0, -1, 0) }, false },
        { Plan with { MacroTargets = new MacroTargetsDto(0, 0, -1) }, false },
        { Plan with { Days = null! }, false },
    };

    [Theory]
    [MemberData(nameof(Plans))]
    public void Making_a_meal_plan(CreateMealPlanCommand command, bool accepted) => Check(new CreateMealPlanCommandValidator(), command, accepted);

    // These used to pass and then crash while the plan was built: the coach saw a server error.
    public static TheoryData<PlannedMealDto, List<PlannedMealDto>?> UnreadableMeals => new()
    {
        { Breakfast with { MealType = "Brunch" }, null },
        { Breakfast with { MealType = "99" }, null },
        { Breakfast with { MealType = null! }, null },
        { Breakfast with { FoodItems = null! }, null },
        { Breakfast, [Breakfast with { MealType = "Brunch" }] },
        { Breakfast, [Breakfast with { MealType = "99" }] },
    };

    [Theory]
    [MemberData(nameof(UnreadableMeals))]
    public void A_meal_the_plan_cannot_hold_is_refused(PlannedMealDto meal, List<PlannedMealDto>? swaps)
    {
        var plan = PlanOf(meal, swaps);

        Check(new CreateMealPlanCommandValidator(), plan, false);
        Check(new UpdateMealPlanCommandValidator(), Edit with { Days = plan.Days }, false);
    }

    // The member is shown one Saturday: with two, the coach's second one would never be seen.
    [Fact]
    public void The_same_weekday_twice_in_one_plan_is_refused()
    {
        var saturday = Plan.Days.Single();
        List<MealPlanDayDto> twoSaturdays = [saturday, saturday with { DayOfWeek = DayOfWeek.Sunday }, saturday];

        Check(new CreateMealPlanCommandValidator(), Plan with { Days = twoSaturdays }, false);
        Check(new UpdateMealPlanCommandValidator(), Edit with { Days = twoSaturdays }, false);
        Check(new UpdateMealPlanCommandValidator(), Edit with { Days = twoSaturdays[..2] }, true);
    }

    private static readonly UpdateMealPlanCommand Edit = new(Id, null, null, null, null, null);

    public static TheoryData<UpdateMealPlanCommand, bool> Edits => new()
    {
        { Edit, true },
        { Edit with { Name = new string('x', 200), Description = new string('x', 2000), DailyCalorieTarget = 1, Days = Plan.Days }, true },
        { Edit with { Name = new string('x', 201) }, false },
        { Edit with { Description = new string('x', 2001) }, false },
        { Edit with { DailyCalorieTarget = 0 }, false },
        { Edit with { Days = [] }, false }, // it would wipe the client's plan; no days sent = days stay
    };

    [Theory]
    [MemberData(nameof(Edits))]
    public void Editing_a_meal_plan(UpdateMealPlanCommand command, bool accepted) => Check(new UpdateMealPlanCommandValidator(), command, accepted);
}
