using GymApp.Modules.Communication.Domain.ValueObjects;

namespace GymApp.Modules.Communication.Application.Notifications;

/// <summary>pt.training_plan notification wording, Arabic first.</summary>
internal static class TrainingPlanTexts
{
    public static NotificationText Assigned(string coachName, string planName) => new(
        "خطة تدريبك الجديدة جاهزة",
        $"خطة \"{planName}\" من كابتن {coachName}. شوف هتعملوا إيه سوا الحصة الجاية.",
        "Your new training plan is ready",
        $"Coach {coachName} made you the plan \"{planName}\". See what you will do together next session.");

    public static NotificationText Updated(string coachName, string planName) => new(
        "تم تعديل خطتك",
        $"خطة \"{planName}\" اتعدّلت من كابتن {coachName}. الحصة الجاية بالتعديلات الجديدة.",
        "Your plan was updated",
        $"Coach {coachName} changed \"{planName}\". Your next session has the changes.");

    /// <summary>
    /// A coach's reminder; their own words when they wrote some. The default never tells the member
    /// to start alone: sessions are done with the coach, who logs them.
    /// </summary>
    public static NotificationText Nudge(string coachName, string? message) => message is null
        ? new NotificationText(
            $"تذكير من كابتن {coachName} 💪",
            "حصتك الجاية مع الكابتن جاهزة في الخطة. تمارينها في التطبيق، والمعاد بالاتفاق مع الكابتن.",
            $"Coach {coachName} is checking in 💪",
            "Your next session with your coach is ready in the plan. See its exercises in the app and set a time with them.")
        : new NotificationText($"رسالة من كابتن {coachName}", message, $"Message from coach {coachName}", message);
}
