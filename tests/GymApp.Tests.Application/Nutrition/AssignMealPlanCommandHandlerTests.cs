using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Nutrition.Application.Abstractions;
using GymApp.Modules.Nutrition.Application.Commands.AssignMealPlan;
using GymApp.Modules.Nutrition.Domain.Diet;
using GymApp.Modules.Nutrition.Domain.Entities;
using GymApp.Modules.Nutrition.Domain.Repositories;
using GymApp.Modules.Nutrition.Domain.ValueObjects;

namespace GymApp.Tests.Application.Nutrition;

/// <summary>
/// POST /nutrition/meal-plans/{id}/assign: a coach hands a meal plan only to their own client.
/// Before, any member id was accepted.
/// </summary>
public class AssignMealPlanCommandHandlerTests
{
    private readonly IMealPlanRepository _mealPlans = Substitute.For<IMealPlanRepository>();
    private readonly IGymPlanService _gymPlan = Substitute.For<IGymPlanService>();
    private readonly INutritionUnitOfWork _unitOfWork = Substitute.For<INutritionUnitOfWork>();
    private readonly ITrainerAssignmentLookup _assignments = Substitute.For<ITrainerAssignmentLookup>();

    private readonly Guid _gymId = Guid.NewGuid();
    private readonly Guid _coach = Guid.NewGuid();
    private readonly Guid _client = Guid.NewGuid();
    private readonly MealPlan _plan;

    public AssignMealPlanCommandHandlerTests()
    {
        _plan = MealPlan.Create(
            _coach,
            _gymId,
            new MealPlanDetails
            {
                Name = "Cutting",
                DailyCalorieTarget = 2000,
                MacroTargets = new MacroTargets(150, 200, 65)
            },
            isTemplate: true);
        _mealPlans.GetByIdAsync(_plan.Id, Arg.Any<CancellationToken>()).Returns(_plan);
        _gymPlan.IsFeatureEnabledAsync(_gymId, "meal_plans", Arg.Any<CancellationToken>()).Returns(true);
        _assignments.GetClientsForTrainerAsync(_coach, _gymId, Arg.Any<CancellationToken>())
            .Returns(new List<Guid> { _client });
    }

    private Task<GymApp.Common.Domain.Result> Assign(Guid memberId) =>
        new AssignMealPlanCommandHandler(_mealPlans, _gymPlan, _unitOfWork, _assignments).Handle(
            new AssignMealPlanCommand(_plan.Id, _coach, memberId), CancellationToken.None);

    [Fact]
    public async Task Own_client_gets_the_meal_plan()
    {
        var result = await Assign(_client);

        result.IsSuccess.Should().BeTrue();
        _plan.ClientId.Should().Be(_client);
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Another_coachs_member_is_refused_and_nothing_is_saved()
    {
        var result = await Assign(Guid.NewGuid());

        result.IsFailure.Should().BeTrue();
        result.Error.Should().Be(DietErrors.NotYourClient);
        _plan.ClientId.Should().BeNull();
        await _unitOfWork.DidNotReceiveWithAnyArgs().SaveChangesAsync(default);
    }
}
