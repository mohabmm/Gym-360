using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Nutrition.Application.Abstractions;
using GymApp.Modules.Nutrition.Application.Diets;
using GymApp.Modules.Nutrition.Application.DTOs;
using GymApp.Modules.Nutrition.Domain.Entities;
using GymApp.Modules.Nutrition.Domain.Repositories;
using GymApp.Modules.Nutrition.IntegrationEvents;

namespace GymApp.Tests.Application.Nutrition;

/// <summary>The coach works out a client's calories, looks through the ready diets and gives one.</summary>
public sealed class GiveReadyDietTests
{
    private const string Diet = "balanced_egyptian";

    private readonly DietCoach _coach = new(Guid.NewGuid(), Guid.NewGuid());
    private readonly Guid _client = Guid.NewGuid();
    private readonly IGymPlanService _features = Substitute.For<IGymPlanService>();
    private readonly IMealPlanRepository _plans = Substitute.For<IMealPlanRepository>();
    private readonly IIntegrationEventPublisher _events = Substitute.For<IIntegrationEventPublisher>();
    private readonly INutritionUnitOfWork _unitOfWork = Substitute.For<INutritionUnitOfWork>();
    private readonly GiveDietCommandHandler _give;
    private readonly DietCatalogQueryHandler _catalog;

    public GiveReadyDietTests()
    {
        MealPlansAre(on: true);
        var assignments = Substitute.For<ITrainerAssignmentLookup>();
        assignments.GetClientsForTrainerAsync(_coach.TrainerId, _coach.GymId, Arg.Any<CancellationToken>()).Returns(new[] { _client });
        var access = new DietAccess(_features, assignments);
        _give = new GiveDietCommandHandler(access, new DietGiver(_plans, _events, _unitOfWork));
        _catalog = new DietCatalogQueryHandler(access);
    }

    private void MealPlansAre(bool on) =>
        _features.IsFeatureEnabledAsync(_coach.GymId, "meal_plans", Arg.Any<CancellationToken>()).Returns(on);

    /// <summary>What the coach picked; the usual one unless said otherwise.</summary>
    private sealed record Picked(string Diet = Diet, int Calories = 2000);

    /// <summary>80 kg, 180 cm, 30 years, trains a few days a week.</summary>
    private static readonly BodyInput Body = new("Male", 30, 180, 80, "Moderate", "Maintain");

    private Task<Result<MealPlanDetailDto>> Give(Picked? picked = null) => GiveTo(_client, picked ?? new Picked());

    private Task<Result<MealPlanDetailDto>> GiveTo(Guid client, Picked picked) =>
        _give.Handle(new GiveDietCommand(_coach, client, picked.Diet, new DietTargetInput(picked.Calories, 150, 200, 60)), default);

    private Task<Result<ReadyDietPreviewDto>> Preview(Picked? picked = null) =>
        _catalog.Handle(new PreviewReadyDietQuery(_coach.GymId, (picked ?? new Picked()).Diet, (picked ?? new Picked()).Calories), default);

    private Task<Result<DailyTargetDto>> Target(BodyInput body) =>
        _catalog.Handle(new CalculateCalorieTargetQuery(_coach.GymId, body), default);

    [Fact]
    public async Task The_client_gets_the_same_week_the_coach_saw_and_is_told()
    {
        var seen = (await Preview()).Value;
        MealPlan? saved = null;
        await _plans.AddAsync(Arg.Do<MealPlan>(p => saved = p), Arg.Any<CancellationToken>());

        var given = (await Give()).Value;

        given.Days.Should().BeEquivalentTo(seen.Days, week => week.WithStrictOrdering().ExcludingMissingMembers());
        given.Days.Should().HaveCount(7);
        (saved!.ClientId, saved.IsTemplate, saved.DailyCalorieTarget).Should().Be((_client, false, 2000));
        _events.Received(1).Enqueue(Arg.Is<MealPlanAssignedIntegrationEvent>(e => e.MemberId == _client && !e.IsEdit));
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    /// <summary>C-20: 164 g of protein in the food, 200 g on the page above it.</summary>
    [Theory]
    [InlineData("fat_loss_high_protein", 2140)]
    [InlineData(Diet, 2000)]
    public async Task The_grams_the_client_aims_at_are_the_ones_in_the_food(string diet, int calories)
    {
        var plan = (await Give(new Picked(diet, calories))).Value;

        plan.MacroTargets!.ProteinGrams.Should().BeApproximately(plan.Days.Average(d => d.PlannedMeals.Sum(m => m.TotalProtein)), 1);
        plan.MacroTargets.CarbsGrams.Should().BeApproximately(plan.Days.Average(d => d.PlannedMeals.Sum(m => m.TotalCarbs)), 1);
        plan.MacroTargets.FatGrams.Should().BeApproximately(plan.Days.Average(d => d.PlannedMeals.Sum(m => m.TotalFat)), 1);
    }

    // Days that repeat need meals of their own: the database keeps a shared one on a single day.
    [Fact]
    public async Task No_two_days_share_a_meal()
    {
        MealPlan? saved = null;
        await _plans.AddAsync(Arg.Do<MealPlan>(p => saved = p), Arg.Any<CancellationToken>());

        await Give();

        var meals = saved!.Days.SelectMany(d => d.PlannedMeals.Concat(d.Alternatives)).ToList();
        meals.Distinct(ReferenceEqualityComparer.Instance).Should().HaveCount(meals.Count);
    }

    [Theory]
    [InlineData(1000, true)]
    [InlineData(5000, true)]
    [InlineData(999, false)]
    [InlineData(5001, false)]
    public async Task Calories_are_1000_to_5000(int calories, bool accepted)
    {
        (await Give(new Picked(Calories: calories))).IsSuccess.Should().Be(accepted);
        (await Preview(new Picked(Calories: calories))).IsSuccess.Should().Be(accepted);
    }

    [Fact]
    public async Task An_unknown_diet_or_another_coachs_client_saves_nothing()
    {
        (await Give(new Picked("nope"))).Error.Code.Should().Be("Nutrition.Diet.NotFound");
        (await Preview(new Picked("nope"))).Error.Code.Should().Be("Nutrition.Diet.NotFound");
        (await GiveTo(Guid.NewGuid(), new Picked())).Error.Code.Should().Be("Nutrition.Diet.Forbidden");

        await _unitOfWork.DidNotReceiveWithAnyArgs().SaveChangesAsync(default);
    }

    // 80 kg, 180 cm, 30 years: 1780 at rest, times 1.55 for moderate activity = 2759.
    [Fact]
    public async Task The_calculator_answers_for_the_body_entered()
    {
        (await Target(Body)).Value.Calories.Should().Be(2760);
        (await Target(Body with { Activity = "Sleepy" })).Error.Code.Should().Be("Nutrition.Diet.InvalidBody");
        (await Target(Body with { Age = 12 })).Error.Code.Should().Be("Nutrition.Diet.InvalidBody");
    }

    [Fact]
    public async Task A_gym_without_meal_plans_gets_none_of_it()
    {
        MealPlansAre(on: false);

        (await Give()).IsFailure.Should().BeTrue();
        (await Preview()).IsFailure.Should().BeTrue();
        (await Target(Body)).IsFailure.Should().BeTrue();
        (await _catalog.Handle(new ListReadyDietsQuery(_coach.GymId, null), default)).IsFailure.Should().BeTrue();
    }
}
