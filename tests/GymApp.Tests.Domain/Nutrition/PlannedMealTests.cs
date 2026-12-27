using GymApp.Modules.Nutrition.Domain.ValueObjects;

namespace GymApp.Tests.Domain.Nutrition;

public sealed class PlannedMealTests
{
    // Opening any saved plan to change it answered 500: reading a plan back adds the foods to the
    // meal one by one, and a new meal held a list that cannot grow.
    [Fact]
    public void A_meal_read_back_from_the_database_takes_its_foods()
    {
        var foods = (ICollection<FoodItem>)new PlannedMeal().FoodItems;

        foods.Add(new FoodItem { Name = "رز" });

        foods.Should().ContainSingle();
        new PlannedMeal().FoodItems.Should().BeEmpty("one meal's foods are not another's");
    }
}
