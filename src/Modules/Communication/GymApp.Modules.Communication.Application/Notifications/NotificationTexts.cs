using System.Globalization;
using GymApp.Modules.Communication.Domain.ValueObjects;

namespace GymApp.Modules.Communication.Application.Notifications;

/// <summary>
/// Wording of every system-generated notification, Arabic first (the product's primary
/// language) with the English counterpart. Kept in one place so the two stay in step.
/// Numbers and dates are formatted culture-invariantly so they read the same on any host.
/// </summary>
internal static class NotificationTexts
{
    private static readonly CultureInfo Inv = CultureInfo.InvariantCulture;

    public static NotificationText SessionCompletedForTrainer() => new(
        "اكتملت الجلسة",
        "تم تسجيل جلسة تدريبية كمكتملة.",
        "Session Completed",
        "A training session has been marked as completed.");

    public static NotificationText SessionCompletedForMember() => new(
        "اكتملت الجلسة",
        "اكتملت جلستك التدريبية. عمل رائع!",
        "Session Completed",
        "Your training session has been completed. Great work!");

    public static NotificationText SessionBooked(DateTime scheduledAt) => new(
        "حجز جلسة جديدة",
        $"قام أحد الأعضاء بحجز جلسة معك يوم {scheduledAt.ToString("dd/MM/yyyy", Inv)} الساعة {scheduledAt.ToString("HH:mm", Inv)}.",
        "New Session Booked",
        $"A member has booked a session with you on {scheduledAt.ToString("MMM dd, yyyy 'at' HH:mm", Inv)}.");

    public static NotificationText WorkoutAssigned(string workoutName) => new(
        "تمرين جديد",
        $"قام مدربك بتعيين تمرين جديد لك: {workoutName}",
        "New Workout Assigned",
        $"Your trainer assigned a new workout: {workoutName}");

    public static NotificationText StreakMilestone(int milestoneDay, string streakType) => new(
        "إنجاز جديد!",
        $"مبروك! بقالك {Days(milestoneDay)} ورا بعض {(streakType == "DailyCheckIn" ? "بتيجي الجيم" : "بتتمرن")}.",
        "Streak Milestone!",
        $"Congratulations! You've reached a {milestoneDay.ToString(Inv)}-day {(streakType == "DailyCheckIn" ? "check-in" : "workout")} streak!");

    private static string Days(int count) => count is >= 3 and <= 10 ? $"{count.ToString(Inv)} أيام" : $"{count.ToString(Inv)} يوم";

    public static NotificationText MembershipExpiring(DateTime expiresAt) => new(
        "اشتراكك على وشك الانتهاء",
        $"ينتهي اشتراكك يوم {expiresAt.ToString("dd/MM/yyyy", Inv)}. جدد الآن للحفاظ على عضويتك.",
        "Membership Expiring Soon",
        $"Your membership expires on {expiresAt.ToString("MMM dd, yyyy", Inv)}. Renew now to keep your access.");

    public static NotificationText PaymentReceived(decimal amount) => new(
        "تم استلام الدفعة",
        $"تم استلام دفعتك بقيمة {amount.ToString("F2", Inv)} جنيه.",
        "Payment Received",
        $"Your payment of {amount.ToString("F2", Inv)} EGP has been received.");

    private static string Stars(int count) => count switch
    {
        1 => "نجمة واحدة",
        2 => "نجمتين",
        _ => $"{count.ToString(Inv)} نجوم",
    };

    public static NotificationText TrainerRated(int stars) => new(
        "تقييم جديد",
        $"حصلت على تقييم {Stars(stars)}.",
        "New Rating Received",
        $"You received a {stars.ToString(Inv)}-star rating.");

    public static NotificationText CoachOfTheMonth(int month, int year) => new(
        "مدرب الشهر!",
        $"مبروك! تم اختيارك مدرب الشهر لشهر {month.ToString(Inv)}/{year.ToString(Inv)}!",
        "Coach of the Month!",
        $"Congratulations! You have been selected as Coach of the Month for {month.ToString(Inv)}/{year.ToString(Inv)}!");

    /// <summary>The words themselves stay in the chat: a phone's lock screen is seen by others.</summary>
    public static NotificationText ChatMessage(string senderName) => new(
        "رسالة جديدة",
        $"عندك رسالة من {senderName}.",
        "New message",
        $"{senderName} sent you a message.");

    public static NotificationText Announcement(string title) => new(
        title,
        $"إعلان جديد: {title}",
        title,
        $"New announcement: {title}");
}
