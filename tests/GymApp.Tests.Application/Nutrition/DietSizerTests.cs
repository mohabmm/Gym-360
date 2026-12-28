using GymApp.Modules.Nutrition.Application.Diets;
using GymApp.Modules.Nutrition.Application.DTOs;
using GymApp.Modules.Nutrition.Domain.Entities;
using GymApp.Modules.Nutrition.Domain.ValueObjects;
using static GymApp.Tests.Application.Nutrition.WrittenDiets;

namespace GymApp.Tests.Application.Nutrition;

/// <summary>
/// A template in the calories of one client: the food on the plate really adds up to them, never to
/// less than a person should eat, in amounts they can serve.
/// </summary>
public sealed class DietSizerTests
{
    [Fact]
    public void A_client_with_other_calories_gets_other_amounts_and_targets()
    {
        var template = Template(Of() with { Target = Of2000 });

        foreach (var (calories, grams) in new[] { (1500, 230m), (2000, 300m), (3000, 450m) })
        {
            var given = DietSizer.CopyOf(template, calories);

            var meal = given.Days[0].PlannedMeals.Single();
            var rice = meal.FoodItems.Single();
            var share = grams / 300;
            rice.Should().Be(new FoodItem
            {
                Name = Rice.Name, Unit = "g", Quantity = grams,
                Calories = Math.Round(2000 * share), Protein = Math.Round(40 * share, 1), Carbs = Math.Round(430 * share, 1), Fat = Math.Round(5 * share, 1),
            });
            (meal.TotalCalories, meal.TotalProtein, meal.TotalCarbs, meal.TotalFat).Should().Be((rice.Calories, rice.Protein, rice.Carbs, rice.Fat));
            given.DailyCalorieTarget.Should().Be(calories);
            given.MacroTargets.Should().Be(new MacroTargets(calories / 20, calories / 10, Math.Round(calories / 40m)));
        }
    }

    [Fact]
    public void The_sizes_offered_stay_near_what_the_coach_wrote()
    {
        // A light plan of the coach's own is not raised, and never sized lower.
        foreach (var (own, min, max) in new[] { (1100, 1100, 1750), (1500, 1200, 2400), (4000, 2400, 5000) })
            DietSizer.RangeOf(Template(Of(Rice with { Calories = own }))).Should().Be(new DietSizeRangeDto(min, max));
    }

    // Found in review: a target of 2000 over meals of 1500 sized "to 1200" gave 900 kcal of food.
    [Fact]
    public void A_target_the_meals_fall_short_of_does_not_shrink_the_food_under_the_floor()
    {
        var template = Template(Of(Rice with { Calories = 1500 }) with { Target = Of2000 });

        DietSizer.CaloriesOf(template).Should().Be(1500, "that is what the client eats");
        DietSizer.RangeOf(template).Should().Be(new DietSizeRangeDto(1200, 2400));
        var smallest = DietSizer.CopyOf(template, 1200);
        smallest.Days[0].PlannedMeals.Sum(m => m.TotalCalories).Should().BeApproximately(1200, 25);
        (smallest.DailyCalorieTarget, smallest.MacroTargets).Should().Be((1200, new MacroTargets(60, 120, 30)));
    }

    /// <summary>C-22: the coach's card said 387 kcal and the client was told 1800 for the same plan.</summary>
    [Fact]
    public void Given_as_written_the_client_is_told_what_the_meals_add_up_to()
    {
        var given = DietSizer.CopyOf(Template(Of(Rice with { Calories = 400 }) with { Target = Of2000 }), null);

        (given.DailyCalorieTarget, given.MacroTargets).Should().Be((400, new MacroTargets(20, 40, 10)));
        DietSizer.CopyOf(Template(Of() with { Target = Of2000 }), null).DailyCalorieTarget.Should().Be(2000, "a target the meals reach is the target");
    }

    [Fact]
    public void A_target_the_meals_nearly_reach_is_what_the_template_is_for() =>
        DietSizer.CaloriesOf(Template(Of(Rice with { Calories = 1930 }) with { Target = Of2000 })).Should().Be(2000);

    // Found in review: with a lunch in the coach's own words, the counted half was called the day.
    [Fact]
    public void With_food_in_the_coachs_own_words_only_their_target_can_say_the_calories()
    {
        var noTarget = Template(Of(Rice with { Calories = 600 }, Typed));
        var withTarget = Template(Of(Rice with { Calories = 600 }, Typed) with { Target = Of2000 });

        (DietSizer.CaloriesOf(noTarget), DietSizer.RangeOf(noTarget)).Should().Be((0, null));
        (DietSizer.CaloriesOf(withTarget), DietSizer.RangeOf(withTarget)).Should().Be((2000, new DietSizeRangeDto(1200, 3200)));
        DietSizer.RangeOf(Template(Of(Typed) with { Target = Of2000 })).Should().BeNull("there is no amount to change");
    }

    [Fact]
    public void Food_in_the_coachs_own_words_stays_as_written_in_every_size()
    {
        var foods = DietSizer.CopyOf(Template(Of(Rice, Typed) with { Target = Of2000 }), 1500).Days[0].PlannedMeals.Single().FoodItems;

        foods[1].Should().Be(new FoodItem { Name = "فول وعيش", Quantity = 1 });
        foods[0].Quantity.Should().Be(230);
    }

    // Found in review: the size sheet opened on an error for a template above the largest size.
    [Fact]
    public void A_template_above_the_largest_size_can_still_be_seen_and_given_as_it_is()
    {
        var template = Template(Of(Rice with { Calories = 5200 }));

        DietSizer.CanBe(template, 5200).Should().BeTrue();
        DietSizer.CanBe(template, 5000).Should().BeTrue();
        DietSizer.CanBe(template, 5100).Should().BeFalse();
    }

    [Fact]
    public void Days_that_differ_are_sized_by_the_week_and_keep_their_difference()
    {
        var written = Of();
        var light = new WrittenDayInput(DayOfWeek.Friday, new() { new("Lunch", "الغدا", null, new() { Rice with { Quantity = 150, Calories = 1000 } }) });
        var template = Template(written with { Days = new() { light, written.Days[0] } });

        var sized = DietSizer.CopyOf(template, 1200);

        DietSizer.CaloriesOf(template).Should().Be(1500);
        sized.Days.Select(d => (d.DayOfWeek, d.PlannedMeals.Single().FoodItems.Single().Quantity))
            .Should().Equal((DayOfWeek.Friday, 120), (written.Days[0].DayOfWeek, 240));
    }

    [Fact]
    public void Amounts_are_ones_a_person_can_serve()
    {
        var plan = Template(Of(
            new("عيش بلدي (Baladi bread (loaf))", 1, "pc", 210, 7, 42, 1),
            new("بيض مسلوق (Boiled egg)", 3, "pc", 234, 18, 1.5m, 15),
            new("فول مدمس (Ful medames)", 200, "g", 188, 13, 30, 1),
            new("لبن (Milk)", 250, "ml", 150, 8, 12, 8),
            new("كشري المحل", 180, "g", 300, 9, 60, 4),
            new("عسل نحل (Honey)", 5, "g", 15, 0, 4, 0)));
        var own = DietSizer.CaloriesOf(plan);

        foreach (var share in new[] { 0.65m, 0.85m, 1.15m, 1.55m })
        {
            var amounts = DietSizer.CopyOf(plan, (int)(own * share)).Days[0].PlannedMeals.Single().FoodItems.Select(f => f.Quantity).ToList();
            (amounts[0] % 0.25m, amounts[1] % 1, amounts[2] % 10, amounts[3] % 50, amounts[4] % 10).Should().Be((0, 0, 0, 0, 0), $"{share} of it");
            amounts.Should().OnlyContain(a => a > 0);
            amounts[5].Should().Be(share > 1.5m ? 10 : 5, "a teaspoon stays a teaspoon, or becomes two");
        }
    }

    [Fact]
    public void A_meal_called_by_its_amount_is_renamed_when_the_amount_changes()
    {
        var plan = Template(Of(new WrittenMealInput("Dinner", "العشا: ٤ بيضات", "Dinner: 4 eggs",
            new() { new("بيض مسلوق (Boiled egg)", 4, "pc", 312, 24, 2, 20) },
            Swap: new WrittenSwapInput("بديل العشا: تونة", "Swap: tuna", new() { new("تونة مصفّاة (Tuna in water)", 150, "g", 174, 39, 0, 1.5m) }))));

        var day = DietSizer.CopyOf(plan, 468).Days[0];

        day.PlannedMeals.Single().FoodItems.Single().Quantity.Should().Be(6);
        (day.PlannedMeals.Single().Name, day.PlannedMeals.Single().Description).Should().Be(("العشا: بيض مسلوق", "Dinner: Boiled egg"));
        (day.Alternatives.Single().Name, day.Alternatives.Single().FoodItems.Single().Quantity).Should().Be(("بديل العشا: تونة", 230));
        DietSizer.CopyOf(plan, 312).Days[0].PlannedMeals.Single().Name.Should().Be("العشا: ٤ بيضات");
    }

    // Found in review: the "1" of "و1 كمان" was taken for an amount, and the fourth food left the name.
    [Fact]
    public void A_meal_of_four_foods_still_says_there_is_one_more()
    {
        var meal = new WrittenMealInput("Lunch", "الغدا: رز مطبوخ وفول وسلطة و1 كمان", "Lunch: Cooked rice, Ful, Salad +1",
            new() { Rice, Rice with { Name = "فول (Ful)" }, Rice with { Name = "سلطة (Salad)" }, Rice with { Name = "عيش (Bread)" } });

        var sized = DietSizer.CopyOf(Template(Of(meal)), 6000).Days[0].PlannedMeals.Single();

        (sized.Name, sized.Description).Should().Be((meal.Name, meal.NameEn));
        sized.FoodItems.Should().HaveCount(4).And.OnlyContain(f => f.Quantity == 230);
    }

    [Fact]
    public void Whatever_the_size_the_name_and_the_coachs_notes_come_along()
    {
        var lunch = new WrittenMealInput("Lunch", "الغدا", "Lunch", new() { Rice }, Note: "بعد التمرين بساعة");
        var template = Template(Of(lunch) with { NameEn = "Cut" });

        foreach (var copy in new[] { DietSizer.CopyOf(template, null), DietSizer.CopyOf(template, 1500) })
        {
            (copy.Name, copy.Description, copy.IsTemplate).Should().Be(("تنشيف", "Cut", false));
            copy.Days.Should().HaveCount(7).And.OnlyContain(d => d.PlannedMeals.Single().Note == "بعد التمرين بساعة" && d.PlannedMeals.Single().Description == "Lunch");
        }
    }
}
