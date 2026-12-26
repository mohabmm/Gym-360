using FluentValidation;
using GymApp.Modules.Nutrition.Application.DTOs;
using GymApp.Modules.Nutrition.Domain.Enums;

namespace GymApp.Modules.Nutrition.Application.Diets;

internal sealed class WriteDietCommandValidator : AbstractValidator<WriteDietCommand>
{
    public WriteDietCommandValidator()
    {
        RuleFor(x => x.ClientId).NotEmpty();
        RuleFor(x => x.Diet).NotNull().SetValidator(new WrittenDietValidator());
    }
}

internal sealed class WrittenDietValidator : AbstractValidator<WrittenDietInput>
{
    private const int DaysInWeek = 7;

    public WrittenDietValidator()
    {
        RuleFor(x => x.Name).NotEmpty().MaximumLength(200);
        RuleFor(x => x.NameEn).MaximumLength(200);
        RuleFor(x => x.Target!.Calories)
            .InclusiveBetween(DietCatalogQueryHandler.MinCalories, DietCatalogQueryHandler.MaxCalories)
            .When(x => x.Target is not null);
        RuleFor(x => x.Target!).Must(HasNoNegativeMacro).When(x => x.Target is not null)
            .WithMessage("Protein, carbs and fat cannot be negative.");
        RuleFor(x => x.Days).NotEmpty();
        RuleFor(x => x.Days)
            .Must(days => days.Count <= DaysInWeek && days.Select(d => d.DayOfWeek).Distinct().Count() == days.Count)
            .When(x => x.Days is not null)
            .WithMessage("Each day of the week can be written once.");
        RuleForEach(x => x.Days).SetValidator(new WrittenDayValidator());
    }

    private static bool HasNoNegativeMacro(DietTargetInput target) =>
        Math.Min(target.ProteinGrams, Math.Min(target.CarbsGrams, target.FatGrams)) >= 0;
}

internal sealed class WrittenDayValidator : AbstractValidator<WrittenDayInput>
{
    private const int MaxMeals = 10;

    public WrittenDayValidator()
    {
        RuleFor(x => x.DayOfWeek).IsInEnum();
        RuleFor(x => x.Meals).NotEmpty();
        RuleFor(x => x.Meals).Must(meals => meals.Count <= MaxMeals).When(x => x.Meals is not null)
            .WithMessage($"A day can have {MaxMeals} meals at most.");
        RuleForEach(x => x.Meals).SetValidator(new WrittenMealValidator());
    }
}

internal sealed class WrittenMealValidator : AbstractValidator<WrittenMealInput>
{
    public WrittenMealValidator()
    {
        RuleFor(x => x.MealType).Must(BeAMealType).WithMessage("The meal type is not recognised.");
        RuleFor(x => x.Name).NotEmpty().MaximumLength(200);
        RuleFor(x => x.NameEn).MaximumLength(500);
        RuleFor(x => x.Note).MaximumLength(500);
        RuleFor(x => x.Foods).NotEmpty().SetValidator(new WrittenFoodsValidator());
        RuleFor(x => x.Swap!.Name).NotEmpty().MaximumLength(200).When(x => x.Swap is not null);
        RuleFor(x => x.Swap!.NameEn).MaximumLength(500).When(x => x.Swap is not null);
        RuleFor(x => x.Swap!.Foods).NotEmpty().SetValidator(new WrittenFoodsValidator()).When(x => x.Swap is not null);
    }

    private static bool BeAMealType(string? value) => DietCatalogQueryHandler.Parse<MealType>(value) is not null;
}

internal sealed class WrittenFoodsValidator : AbstractValidator<List<FoodItemDto>>
{
    private const int MaxFoods = 20;
    private const decimal MaxAmount = 10_000;

    public WrittenFoodsValidator()
    {
        RuleFor(x => x.Count).LessThanOrEqualTo(MaxFoods);
        RuleForEach(x => x).ChildRules(food =>
        {
            food.RuleFor(f => f.Name).NotEmpty().MaximumLength(200);
            food.RuleFor(f => f.Unit).NotNull().MaximumLength(50);
            food.RuleFor(f => f.Quantity).GreaterThan(0).LessThanOrEqualTo(MaxAmount);
            food.RuleFor(f => f.Calories).InclusiveBetween(0, MaxAmount);
            food.RuleFor(f => f.Protein).InclusiveBetween(0, MaxAmount);
            food.RuleFor(f => f.Carbs).InclusiveBetween(0, MaxAmount);
            food.RuleFor(f => f.Fat).InclusiveBetween(0, MaxAmount);
        });
    }
}
