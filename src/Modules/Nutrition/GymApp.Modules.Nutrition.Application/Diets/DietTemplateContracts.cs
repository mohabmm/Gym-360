using GymApp.Common.Application.Messaging;
using GymApp.Modules.Nutrition.Application.DTOs;

namespace GymApp.Modules.Nutrition.Application.Diets;

/// <summary>The daily calories a template can be sized to; outside them the portions stop making sense.</summary>
public sealed record DietSizeRangeDto(int Min, int Max)
{
    public bool Holds(int calories) => calories >= Min && calories <= Max;
}

/// <summary>
/// One of the coach's own diet templates. <paramref name="Calories"/>: what the client eats in a day
/// (0 = not known). <paramref name="Sizes"/> null = it can only be given as written, as its calories
/// are not known. <paramref name="HasTypedFoods"/>: some foods are in the
/// coach's own words, and those stay as written in every size.
/// </summary>
public sealed record DietTemplateDto(
    Guid Id, string Name, string? NameEn, int Calories, int MealsPerDay, DietSizeRangeDto? Sizes, bool HasTypedFoods);

/// <summary>A client the coach can give a diet to, and the plan they follow now (null = none).</summary>
public sealed record DietClientDto(Guid ClientId, string? PlanName, string? PlanNameEn, int Calories);

/// <summary>Who gets the template, and the daily calories it is sized to for them (null = as written).</summary>
public sealed record SharedClientInput(Guid ClientId, int? Calories = null);

public sealed record SharedDietDto(int Clients);

/// <summary>One of the coach's templates.</summary>
public sealed record DietTemplateRef(DietCoach Coach, Guid TemplateId);

public sealed record ListDietTemplatesQuery(DietCoach Coach) : IQuery<IReadOnlyList<DietTemplateDto>>;

public sealed record GetDietTemplateQuery(DietTemplateRef Template) : IQuery<MealPlanDetailDto>;

/// <summary>The template's week in the amounts a client of <paramref name="Calories"/> would get.</summary>
public sealed record PreviewDietTemplateQuery(DietTemplateRef Template, int Calories) : IQuery<IReadOnlyList<MealPlanDayDto>>;

public sealed record CreateDietTemplateCommand(DietCoach Coach, WrittenDietInput Diet) : ICommand<MealPlanDetailDto>;

/// <summary>Changes the template only: a plan already given from it stays as the client has it.</summary>
public sealed record ChangeDietTemplateCommand(DietTemplateRef Template, WrittenDietInput Diet) : ICommand<MealPlanDetailDto>;

/// <summary>Deletes the template only: clients keep the plans given from it. Answers with its id.</summary>
public sealed record DeleteDietTemplateCommand(DietTemplateRef Template) : ICommand<Guid>;

public sealed record ListDietClientsQuery(DietCoach Coach) : IQuery<IReadOnlyList<DietClientDto>>;

/// <summary>Gives each client a copy of the template, sized for them: everyone gets theirs or no one does.</summary>
public sealed record ShareDietTemplateCommand(DietTemplateRef Template, List<SharedClientInput> Clients) : ICommand<SharedDietDto>;
