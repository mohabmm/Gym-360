using GymApp.Modules.Communication.Domain.ValueObjects;

namespace GymApp.Modules.Communication.Application.Notifications;

/// <summary>pt.success_stories wording, Arabic first with the English counterpart.</summary>
internal static class SuccessStoryTexts
{
    public static NotificationText SubmittedForStaff(string memberName) => new(
        "قصة نجاح جديدة للمراجعة",
        $"{memberName}: صورة قبل وبعد مستنية موافقتكم عشان تظهر للأعضاء الجدد.",
        "New success story to review",
        $"{memberName} shared a before/after. Review it so new members can see it.");

    public static NotificationText ApprovedForMember() => new(
        "قصتك بقت ظاهرة",
        "الجيم وافق على قصة نجاحك. أعضاء جدد هيشوفوا إنجازك. سحبها ممكن في أي وقت من صفحة تقدمي.",
        "Your story is live",
        "The gym approved your success story. New members will see what you achieved. You can withdraw it any time from My Progress.");

    /// <summary>Said kindly, and that the photos stayed private: that is what they would worry about.</summary>
    /// <param name="reason">What the gym wrote to them, if anything.</param>
    public static NotificationText RejectedForMember(string? reason = null) => new(
        "قصتك مش هتتنشر المرة دي",
        $"الجيم شاف قصتك وقرر ماينشرهاش.{Quoted("كتبوا لك", reason)} صورك لسه ليك لوحدك، ولو عندك سؤال الاستقبال موجود.",
        "Your story will not be shown this time",
        $"The gym looked at your story and decided not to publish it.{Quoted("They wrote", reason)} Your photos are still only yours. For any question, ask reception.");

    public static NotificationText TakenDownForMember(string? reason = null) => new(
        "قصتك مابقتش ظاهرة للأعضاء",
        $"الجيم شال قصتك من العرض.{Quoted("كتبوا لك", reason)} صورك رجعت ليك لوحدك، ولو عندك سؤال الاستقبال موجود.",
        "Your story is no longer shown",
        $"The gym took your story off the list members see.{Quoted("They wrote", reason)} Your photos are only yours again. For any question, ask reception.");

    private static string Quoted(string who, string? reason) =>
        string.IsNullOrWhiteSpace(reason) ? string.Empty : $" {who}: «{reason.Trim()}».";
}
