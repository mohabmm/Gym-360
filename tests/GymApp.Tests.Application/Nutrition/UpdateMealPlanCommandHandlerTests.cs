using GymApp.Common.Domain;
using GymApp.Modules.Nutrition.Application.Abstractions;
using GymApp.Modules.Nutrition.Application.Commands.UpdateMealPlan;
using GymApp.Modules.Nutrition.Application.DTOs;
using GymApp.Modules.Nutrition.Domain.Entities;
using GymApp.Modules.Nutrition.Domain.Errors;
using GymApp.Modules.Nutrition.Domain.Repositories;
using GymApp.Modules.Nutrition.Domain.ValueObjects;

namespace GymApp.Tests.Application.Nutrition;

/// <summary>The coach edits a meal plan he made: what he sends replaces the old, the rest stays.</summary>
public sealed class UpdateMealPlanCommandHandlerTests
{
    private readonly Guid _coach = Guid.NewGuid();
    private readonly IMealPlanRepository _plans = Substitute.For<IMealPlanRepository>();
    private readonly INutritionUnitOfWork _unitOfWork = Substitute.For<INutritionUnitOfWork>();
    private readonly MealPlan _plan;
    private readonly UpdateMealPlanCommand _nothing;

    public UpdateMealPlanCommandHandlerTests()
    {
        _plan = MealPlan.Create(_coach, Guid.NewGuid(), new MealPlanDetails
        {
            Name = "Cut", Description = "First month", DailyCalorieTarget = 2000, MacroTargets = new MacroTargets(150, 200, 65),
        }, isTemplate: false);
        _plan.AddDay(MealPlanDay.Create(_plan.Id, DayOfWeek.Saturday, []));
        _plan.AddDay(MealPlanDay.Create(_plan.Id, DayOfWeek.Sunday, []));
        _plans.GetByIdAsync(_plan.Id, Arg.Any<CancellationToken>()).Returns(_plan);
        _nothing = new UpdateMealPlanCommand(_plan.Id, null, null, null, null, null, _coach);
    }

    private Task<Result> Update(UpdateMealPlanCommand command) =>
        new UpdateMealPlanCommandHandler(_plans, _unitOfWork).Handle(command, default);

    private static MealPlanDayDto Day(DayOfWeek day, string meal) =>
        new(day, [new PlannedMealDto("Breakfast", meal, null, [new FoodItemDto("Eggs", 3, "piece", 210, 18, 1, 15)], 210, 18, 1, 15)]);

    // The new days used to be added after the old ones: the plan had two Saturdays, and the member,
    // who is shown the first, never saw the coach's change.
    [Fact]
    public async Task New_days_replace_the_old_ones()
    {
        (await Update(_nothing with { Days = [Day(DayOfWeek.Saturday, "Eggs"), Day(DayOfWeek.Monday, "Eggs")] })).IsSuccess.Should().BeTrue();

        _plan.Days.Select(d => d.DayOfWeek).Should().Equal(DayOfWeek.Saturday, DayOfWeek.Monday);
        _plan.Days[0].PlannedMeals.Single().Name.Should().Be("Eggs");
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Changing_the_calories_keeps_the_name_macros_and_days()
    {
        await Update(_nothing with { DailyCalorieTarget = 1800 });

        _plan.DailyCalorieTarget.Should().Be(1800);
        _plan.Name.Should().Be("Cut");
        _plan.MacroTargets.Should().Be(new MacroTargets(150, 200, 65));
        _plan.Days.Should().HaveCount(2);
    }

    [Fact]
    public async Task Changing_the_name_and_macros_keeps_the_description_and_calories()
    {
        await Update(_nothing with { Name = "Bulk", MacroTargets = new MacroTargetsDto(180, 300, 80) });

        (_plan.Name, _plan.Description, _plan.DailyCalorieTarget).Should().Be(("Bulk", "First month", 2000));
        _plan.MacroTargets.Should().Be(new MacroTargets(180, 300, 80));
    }

    [Fact]
    public async Task Changing_only_the_name_is_kept()
    {
        await Update(_nothing with { Name = "Bulk" });

        _plan.Name.Should().Be("Bulk");
    }

    [Fact]
    public async Task Changing_only_the_macros_is_kept()
    {
        await Update(_nothing with { MacroTargets = new MacroTargetsDto(180, 300, 80) });

        _plan.MacroTargets.Should().Be(new MacroTargets(180, 300, 80));
    }

    // Changing only the description used to be dropped, and the coach was told it was saved.
    [Fact]
    public async Task Changing_only_the_description_is_kept()
    {
        await Update(_nothing with { Description = "Second month" });

        _plan.Description.Should().Be("Second month");
    }

    [Fact]
    public async Task Another_coachs_plan_is_not_touched()
    {
        var result = await Update(_nothing with { Name = "Mine now", CallerId = Guid.NewGuid() });

        result.Error.Should().Be(NutritionErrors.MealPlanForbidden);
        _plan.Name.Should().Be("Cut");
        await _unitOfWork.DidNotReceiveWithAnyArgs().SaveChangesAsync(default);
    }
}
