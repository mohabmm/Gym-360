using GymApp.Modules.Nutrition.Domain.Entities;
using GymApp.Modules.Nutrition.Domain.Enums;
using GymApp.Modules.Nutrition.Domain.Repositories;
using GymApp.Modules.Nutrition.Domain.ValueObjects;
using GymApp.Modules.Nutrition.Infrastructure.Persistence;
using GymApp.Tests.Integration.Abstractions;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.Records;

/// <summary>What a member ate and drank, and the diet they follow: theirs, in that gym, on that day.</summary>
public sealed class FoodAndWaterRecordsTests : RecordsTest
{
    private readonly RecordShelf _shelf;

    public FoodAndWaterRecordsTests(IntegrationTestWebAppFactory factory) : base(factory) => _shelf = RecordShelf.Of<NutritionDbContext>(factory);

    private WaterLog Water()
    {
        var log = WaterLog.Create(Member, Gym, Day);
        log.AddEntry(250);
        return log;
    }

    private Task<WaterLog> DrinkAsync(int ml) => InScopeAsync((IWaterLogRepository logs) => logs.UpsertAndAppendEntryAsync(new WaterIntake(Member, Gym, Day, ml)));

    private Task<WaterLog?> DayAsync() => InScopeAsync((IWaterLogRepository logs) => logs.GetByUserAndDateAsync(Member, Gym, Day));

    private async Task<TResult> InScopeAsync<TService, TResult>(Func<TService, Task<TResult>> ask) where TService : notnull
    {
        using var scope = Factory.Services.CreateScope();
        return await ask(scope.ServiceProvider.GetRequiredService<TService>());
    }

    [Fact]
    public async Task Water_is_read_by_member_gym_and_day_with_its_glasses()
    {
        var mine = await _shelf.PutAsync(Water);
        await _shelf.PutNeighboursAsync(Water, (nameof(WaterLog.UserId), Another), (nameof(WaterLog.Date), Day.AddDays(1)));
        var logs = GetService<IWaterLogRepository>();

        var day = await logs.GetByUserAndDateAsync(Member, Gym, Day);

        day!.Id.Should().Be(mine.Id);
        day.Entries.Select(e => e.AmountMl).Should().Equal(250);
        (await logs.GetByUserAndDateAsync(Member, Another, Day)).Should().BeNull();
        (await logs.GetByUserAndDateAsync(Member, Gym, Day.AddDays(-1))).Should().BeNull();
    }

    [Fact]
    public async Task Every_glass_is_added_to_the_same_day()
    {
        await DrinkAsync(250);
        await DrinkAsync(500);

        var day = await DayAsync();
        day!.TotalMl.Should().Be(750);
        day.Entries.Select(e => e.AmountMl).Should().BeEquivalentTo([250, 500]);
    }

    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public async Task Glasses_tapped_at_the_same_moment_all_count_once(bool afterAFirstOne)
    {
        if (afterAFirstOne)
            await DrinkAsync(100);
        int[] glasses = [150, 250, 350, 500];

        await Task.WhenAll(glasses.Select(ml => Task.Run(() => DrinkAsync(ml))));

        var day = await DayAsync();
        int[] all = afterAFirstOne ? [100, .. glasses] : glasses;
        day!.Entries.Select(e => e.AmountMl).Should().BeEquivalentTo(all);
        day.TotalMl.Should().Be(all.Sum());
    }

    [Fact]
    public async Task A_glass_taken_back_while_others_are_added_leaves_alone_and_the_total_is_right()
    {
        await DrinkAsync(100);
        var mistake = (await DrinkAsync(500)).Entries.Single(e => e.AmountMl == 500).Id;
        int[] glasses = [150, 250, 350];

        var takenBack = Task.Run(() => InScopeAsync((IWaterLogRepository logs) => logs.TakeBackEntryAsync(Member, mistake)));
        await Task.WhenAll(glasses.Select(ml => (Task)Task.Run(() => DrinkAsync(ml))).Append(takenBack));

        (await takenBack).Should().BeTrue();
        var day = await DayAsync();
        day!.Entries.Select(e => e.AmountMl).Should().BeEquivalentTo([100, .. glasses]);
        day.TotalMl.Should().Be(850);
    }

    private FoodLog Food()
    {
        var log = FoodLog.Create(Member, Gym, Day);
        log.AddMeal(MealType.Breakfast, [new FoodItem { Name = "بيض مسلوق (Boiled egg)", Quantity = 2, Unit = "pc", Calories = 156 }]);
        return log;
    }

    [Fact]
    public async Task The_food_diary_is_read_by_member_gym_and_days_newest_first()
    {
        var today = await _shelf.PutAsync(Food);
        var yesterday = await _shelf.PutAsync(Food, (nameof(FoodLog.Date), Day.AddDays(-1)));
        var before = await _shelf.PutAsync(Food, (nameof(FoodLog.Date), Day.AddDays(-2)));
        await _shelf.PutNeighboursAsync(Food, (nameof(FoodLog.UserId), Another), (nameof(FoodLog.Date), Day.AddDays(1)));
        var logs = GetService<IFoodLogRepository>();

        (await logs.GetByUserAndDateAsync(Member, Gym, Day))!.Id.Should().Be(today.Id);
        (await logs.GetByUserAndDateAsync(Member, Another, Day)).Should().BeNull();
        (await logs.GetByUserAsync(Member, Another, new DateRange(Day, Day))).Should().BeEmpty();
        var days = await logs.GetByUserAsync(Member, Gym, new DateRange(Day.AddDays(-2), Day));
        days.Select(d => d.Id).Should().Equal(today.Id, yesterday.Id, before.Id);
        days.Should().OnlyContain(d => d.Meals.Single().FoodItemCount == 1);
        (await logs.GetByMealIdAsync(yesterday.Meals[0].Id))!.Id.Should().Be(yesterday.Id);
    }

    private static FoodDatabase FoodCalled(string english) => FoodDatabase.Create(new FoodDatabaseDetails
    {
        Name = english, NameArabic = "كشرينا", Category = "test", ServingSize = 100, ServingUnit = "g",
        CaloriesPerServing = 130, ProteinPerServing = 3, CarbsPerServing = 28, FatPerServing = 1,
    });

    [Fact]
    public async Task The_food_list_comes_by_name_without_what_was_taken_off_it()
    {
        var last = await _shelf.PutAsync(() => FoodCalled("Zkoshary"));
        var first = await _shelf.PutAsync(() => FoodCalled("Akoshary"));
        var off = await _shelf.PutAsync(() => FoodCalled("Bkoshary"), (nameof(FoodDatabase.IsActive), false));

        var foods = (await GetService<IFoodDatabaseRepository>().GetActiveAsync()).Select(f => f.Id).ToList();

        foods.Should().ContainInOrder(first.Id, last.Id).And.NotContain(off.Id);
    }

    private MealPlan Diet() => MealPlan.Create(Coach, Gym, new MealPlanDetails { Name = "دايت", DailyCalorieTarget = 1800, MacroTargets = new(130, 180, 60) }, isTemplate: false);

    private Task<MealPlan> GivenOn(DateTime day, params (string, object?)[] with) => _shelf.PutAsync(Diet,
        [(nameof(MealPlan.ClientId), Member), (nameof(MealPlan.CreatedAt), day), (nameof(MealPlan.UpdatedAt), day), .. with]);

    [Fact]
    public async Task A_member_follows_the_diet_given_last_and_a_week_is_judged_by_the_diets_of_its_days()
    {
        var first = await GivenOn(Noon.AddDays(-20));
        var second = await GivenOn(Noon.AddDays(-10));
        var third = await GivenOn(Noon.AddDays(-3));
        var elsewhere = await GivenOn(Noon, (nameof(MealPlan.GymId), Another));
        var otherMember = await GivenOn(Noon.AddDays(1), (nameof(MealPlan.ClientId), Another));
        var template = await GivenOn(Noon.AddDays(2), (nameof(MealPlan.ClientId), null), (nameof(MealPlan.IsTemplate), true));
        await GivenOn(Noon.AddDays(3), (nameof(MealPlan.IsTemplate), true));
        var plans = GetService<IMealPlanRepository>();
        var member = new GymClient(Member, Gym);

        (await plans.GetCurrentForClientAsync(member))!.Id.Should().Be(third.Id);
        (await plans.GetForClientSinceAsync(member, Noon.AddDays(-7))).Select(p => p.Id).Should().Equal([second.Id, third.Id], "the week started on the second diet");
        (await plans.GetForClientSinceAsync(member, Noon.AddDays(-10))).Select(p => p.Id).Should().Equal([first.Id, second.Id, third.Id], "that day began on the first");
        (await plans.GetForClientSinceAsync(member, Noon.AddDays(-30))).Select(p => p.Id).Should().Equal(first.Id, second.Id, third.Id);
        (await plans.GetTemplatesAsync(new GymCoach(Coach, Gym))).Select(p => p.Id).Should().Contain(template.Id).And.NotContain(third.Id);
        (await plans.GetTemplatesAsync(new GymCoach(Another, Gym))).Should().BeEmpty();
        (await plans.GetTemplatesAsync(new GymCoach(Coach, elsewhere.GymId))).Should().BeEmpty();
        (await plans.GetCurrentForClientsAsync(Gym, [Member])).Select(p => p.ClientId).Should().Equal(Member);
        (await plans.GetCurrentForClientsAsync(elsewhere.GymId, [otherMember.ClientId!.Value])).Should().BeEmpty();
    }

    [Fact]
    public async Task A_diet_changed_twice_in_a_day_shows_the_newest_everywhere()
    {
        await GivenOn(Noon.AddHours(-1), (nameof(MealPlan.Name), "القديم"), (nameof(MealPlan.UpdatedAt), Noon));
        await GivenOn(Noon, (nameof(MealPlan.Name), "الجديد"));
        var plans = GetService<IMealPlanRepository>();

        (await plans.GetCurrentForClientAsync(new GymClient(Member, Gym)))!.Name.Should().Be("الجديد");
        (await plans.GetCurrentForClientsAsync(Gym, [Member])).Select(p => p.Name).Should().Equal("الجديد");
    }

    [Fact]
    public async Task Plans_are_listed_for_their_coach_or_their_client_in_that_gym_the_last_changed_first()
    {
        var old = await GivenOn(Noon.AddDays(-20));
        var changed = await GivenOn(Noon.AddDays(-30), (nameof(MealPlan.UpdatedAt), Noon));
        var otherCoach = await GivenOn(Noon.AddDays(-25), (nameof(MealPlan.TrainerId), Another));
        var otherClient = await GivenOn(Noon.AddDays(-40), (nameof(MealPlan.ClientId), Another));
        await GivenOn(Noon, (nameof(MealPlan.GymId), Another));
        var plans = GetService<IMealPlanRepository>();

        (await plans.GetByTrainerAsync(Coach, Gym)).Select(p => p.Id).Should().Equal(changed.Id, old.Id, otherClient.Id);
        (await plans.GetByClientAsync(Member, Gym)).Select(p => p.Id).Should().Equal(changed.Id, old.Id, otherCoach.Id);
    }
}
