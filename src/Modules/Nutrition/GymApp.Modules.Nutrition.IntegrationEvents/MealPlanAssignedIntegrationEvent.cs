using GymApp.Common.Domain;

namespace GymApp.Modules.Nutrition.IntegrationEvents;

/// <summary>
/// A coach gave a member a diet plan (the member is notified). <paramref name="DailyCalories"/> is 0
/// when the coach wrote the plan without a calorie target; <paramref name="IsEdit"/> when they
/// changed the plan the member already follows.
/// </summary>
public sealed record MealPlanAssignedIntegrationEvent(
    Guid MealPlanId,
    Guid GymId,
    Guid TrainerId,
    Guid MemberId,
    string PlanName,
    int DailyCalories,
    bool IsEdit = false) : IIntegrationEvent;
