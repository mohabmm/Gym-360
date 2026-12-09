using GymApp.Modules.Communication.Domain.ValueObjects;

namespace GymApp.Modules.Communication.Application.Notifications;

/// <summary>pt.success_stories wording, Arabic first with the English counterpart.</summary>
internal static class SuccessStoryTexts
{
    public static NotificationText SubmittedForStaff(string memberName) => new(
        "قصة نجاح جديدة للمراجعة",
        $"{memberName} شارك صورة قبل وبعد. راجعها ووافق عليها عشان تظهر للأعضاء الجدد.",
        "New success story to review",
        $"{memberName} shared a before/after. Review it so new members can see it.");

    public static NotificationText ApprovedForMember() => new(
        "قصتك بقت ظاهرة",
        "الجيم وافق على قصة نجاحك. أعضاء جدد هيشوفوا إنجازك. تقدر تسحبها في أي وقت من صفحة تقدمي.",
        "Your story is live",
        "The gym approved your success story. New members will see what you achieved. You can withdraw it any time from My Progress.");
}
