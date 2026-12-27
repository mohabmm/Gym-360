using GymApp.Modules.Nutrition.Application.Diets;
using GymApp.Modules.Nutrition.Application.DTOs;

namespace GymApp.Tests.Application.Validators;

/// <summary>The limits of the diet a coach writes: each row changes one thing in a good plan.</summary>
public sealed class WrittenDietValidatorTests
{
    private static readonly FoodItemDto Rice = new("رز", 150, "g", 195, 4, 43, 0.5m);
    private static readonly WrittenMealInput Lunch = new("Lunch", "الغدا", "Lunch", [Rice]);
    private static readonly WrittenSwapInput Swap = new("مكرونة", null, [Rice]);
    private static readonly WrittenDietInput Good = Diet(Lunch);

    private static string Text(int length) => new('x', length);

    private static WrittenDietInput Diet(params WrittenMealInput[] meals) =>
        new("خطة", null, null, [new WrittenDayInput(DayOfWeek.Saturday, [.. meals])]);

    private static WrittenDietInput With(FoodItemDto food) => Diet(Lunch with { Foods = [food] });

    private static WrittenDietInput With(WrittenSwapInput swap) => Diet(Lunch with { Swap = swap });

    private static bool Accepts(WrittenDietInput diet, Guid? client = null) =>
        new WriteDietCommandValidator().Validate(
            new WriteDietCommand(new DietCoach(Guid.NewGuid(), Guid.NewGuid()), client ?? Guid.NewGuid(), diet)).IsValid;

    public static TheoryData<WrittenDietInput> Largest => new()
    {
        Good with { Name = Text(200), NameEn = Text(200), Target = new DietTargetInput(5000, 0, 0, 0) },
        Diet(Lunch with { Name = Text(200), NameEn = Text(500), Note = Text(500), Swap = new WrittenSwapInput(Text(200), Text(500), [Rice]) }),
        Diet([.. Enumerable.Repeat(Lunch, 10)]),
        Diet(Lunch with { Foods = [.. Enumerable.Repeat(Rice, 20)] }),
        With(new FoodItemDto(Text(200), 10_000, Text(50), 0, 0, 0, 0)),
    };

    [Theory]
    [MemberData(nameof(Largest))]
    public void The_largest_plan_is_accepted(WrittenDietInput diet) => Accepts(diet).Should().BeTrue();

    public static TheoryData<WrittenDietInput> TooMuch => new()
    {
        Good with { Name = "" },
        Good with { Name = Text(201) },
        Good with { NameEn = Text(201) },
        Good with { Target = new DietTargetInput(5001, 0, 0, 0) },
        Good with { Target = new DietTargetInput(2000, -1, 200, 60) },
        Good with { Target = new DietTargetInput(2000, 150, -1, 60) },
        Good with { Target = new DietTargetInput(2000, 150, 200, -1) },
        Good with { Days = [new WrittenDayInput((DayOfWeek)7, [Lunch])] },
        Diet(),
        Diet([.. Enumerable.Repeat(Lunch, 11)]),
        Diet(Lunch with { Name = "" }),
        Diet(Lunch with { Name = Text(201) }),
        Diet(Lunch with { NameEn = Text(501) }),
        Diet(Lunch with { Note = Text(501) }),
        Diet(Lunch with { Foods = [.. Enumerable.Repeat(Rice, 21)] }),
    };

    [Theory]
    [MemberData(nameof(TooMuch))]
    public void A_plan_over_a_limit_is_refused(WrittenDietInput diet) => Accepts(diet).Should().BeFalse();

    public static TheoryData<WrittenDietInput> WrongFoods => new()
    {
        Diet(Lunch with { MealType = "99" }),
        With(Rice with { Name = Text(201) }),
        With(Rice with { Unit = Text(51) }),
        With(Rice with { Quantity = 10_001 }),
        With(Rice with { Calories = -1 }),
        With(Rice with { Protein = -1 }),
        With(Rice with { Carbs = -1 }),
        With(Rice with { Fat = -1 }),
        With(Swap with { Name = "" }),
        With(Swap with { NameEn = Text(501) }),
        With(Swap with { Foods = [] }),
        With(Swap with { Foods = [Rice with { Quantity = 0 }] }),
    };

    [Theory]
    [MemberData(nameof(WrongFoods))]
    public void A_wrong_food_or_swap_is_refused(WrittenDietInput diet) => Accepts(diet).Should().BeFalse();

    [Fact]
    public void A_plan_is_for_a_client() => Accepts(Good, client: Guid.Empty).Should().BeFalse();
}
