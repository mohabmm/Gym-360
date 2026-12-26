using GymApp.Modules.Communication.Domain.ValueObjects;
using GymApp.Modules.Nutrition.IntegrationEvents;

namespace GymApp.Modules.Communication.Application.Notifications;

/// <summary>Diet plan notification wording, Arabic first.</summary>
internal static class MealPlanTexts
{
    public static NotificationText For(string coachName, MealPlanAssignedIntegrationEvent e) =>
        e.IsEdit ? Changed(coachName) : Assigned(coachName, e.PlanName, e.DailyCalories);

    /// <summary>The calories are left out when the coach wrote the plan without a target.</summary>
    private static NotificationText Assigned(string coachName, string planName, int calories)
    {
        var (ar, en) = calories > 0
            ? ($" على قد احتياجك: {calories} سعرة في اليوم", $" for your needs: {calories} kcal a day")
            : (string.Empty, string.Empty);
        return new NotificationText(
            "خطة أكلك جاهزة 🍽",
            $"جهّز لك الكابتن {coachName} خطة \"{planName}\"{ar}. افتح التطبيق وشوف أكل النهارده.",
            "Your diet plan is ready 🍽",
            $"Coach {coachName} made you \"{planName}\"{en}. Open the app to see today's meals.");
    }

    private static NotificationText Changed(string coachName) => new(
        "خطة أكلك اتعدلت 🍽",
        $"الكابتن {coachName} عدّل خطة أكلك. افتح التطبيق وشوف أكل النهارده.",
        "Your diet plan has changed 🍽",
        $"Coach {coachName} changed your diet plan. Open the app to see today's meals.");
}
