using GymApp.Common.Application.Messaging;
using GymApp.Modules.Nutrition.Application.DTOs;

namespace GymApp.Modules.Nutrition.Application.Queries.GetMealPlanDetail;

/// <summary>One plan. A coach's template is found by that coach only (<paramref name="CallerId"/>).</summary>
public sealed record GetMealPlanDetailQuery(Guid MealPlanId, Guid CallerId) : IQuery<MealPlanDetailDto>;
