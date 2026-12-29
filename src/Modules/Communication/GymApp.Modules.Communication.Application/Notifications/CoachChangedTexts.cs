using GymApp.Modules.Communication.Domain.ValueObjects;

namespace GymApp.Modules.Communication.Application.Notifications;

/// <summary>
/// A coach stopped working at the gym and another goes on with the clients. Nothing about why: only
/// who it is now, and that the sessions are all there.
/// </summary>
internal static class CoachChangedTexts
{
    public static NotificationText ForMember(string coachName) => new(
        $"حصصك الجاية مع كابتن {coachName}",
        "كل الحصص الباقية في الباقة زي ما هي.",
        $"Your next sessions are with Coach {coachName}",
        "All the sessions left in your package are still there.");

    /// <param name="names">The clients, one or more.</param>
    public static NotificationText ForCoach(IReadOnlyList<string> names) => new(
        names.Count == 1 ? $"عميل جديد معاك: {names[0]}" : $"عملاء جداد معاك: {names.Count}",
        names.Count == 1 ? "بالحصص الباقية في الباقة، زي ما هي." : $"{string.Join("، ", names)}. كل واحد بالحصص الباقية في باقته.",
        names.Count == 1 ? $"New client for you: {names[0]}" : $"New clients for you: {names.Count}",
        names.Count == 1 ? "With all the sessions left in the package." : $"{string.Join(", ", names)}. Each with the sessions left in their package.");
}
