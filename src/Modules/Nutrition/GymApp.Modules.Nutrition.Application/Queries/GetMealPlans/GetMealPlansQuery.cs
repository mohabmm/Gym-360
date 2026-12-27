using GymApp.Common.Application.Messaging;
using GymApp.Modules.Nutrition.Application.DTOs;

namespace GymApp.Modules.Nutrition.Application.Queries.GetMealPlans;

/// <summary>The plans a coach made. Their templates are listed for themselves only (<paramref name="CallerId"/>).</summary>
public sealed record GetMealPlansQuery(
    Guid TrainerId,
    Guid GymId,
    Guid CallerId) : IQuery<List<MealPlanDto>>;
