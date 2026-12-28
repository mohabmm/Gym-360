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

    public static NotificationText SessionCompletedForTrainer(string memberName) => new(
        "اتسجّلت الحصة",
        $"سجّلت حصة لـ {memberName}.",
        "Session Completed",
        $"You recorded a session for {memberName}.");

    public static NotificationText SessionCompletedForMember() => new(
        "خلصت حصتك",
        "خلصت حصتك مع مدربك. عمل رائع!",
        "Session Completed",
        "Your training session has been completed. Great work!");

    public static NotificationText SessionBooked(DateTime scheduledAt) => new(
        "حجز حصة جديدة",
        $"قام أحد الأعضاء بحجز حصة معك يوم {scheduledAt.ToString("dd/MM/yyyy", Inv)} الساعة {scheduledAt.ToString("HH:mm", Inv)}.",
        "New Session Booked",
        $"A member has booked a session with you on {scheduledAt.ToString("MMM dd, yyyy 'at' HH:mm", Inv)}.");

    public static NotificationText WorkoutAssigned(string workoutName) => new(
        "تمرين جديد",
        $"قام مدربك بتعيين تمرين جديد لك: {workoutName}",
        "New Workout Assigned",
        $"Your trainer assigned a new workout: {workoutName}");

    public static NotificationText StreakMilestone(ReachedStreak streak) => new(
        "إنجاز جديد!",
        $"مبروك! بقالك {ArabicCount.Days(streak.Days)} ورا بعض {(streak.IsOfCheckIns ? "بتيجي الجيم" : "بتتمرن")}.",
        "Streak Milestone!",
        $"Congratulations! You've reached a {streak.Days.ToString(Inv)}-day {(streak.IsOfCheckIns ? "check-in" : "workout")} streak!");

    public static NotificationText MembershipExpiring(DateTime expiresAt) => new(
        "اشتراكك على وشك الانتهاء",
        $"ينتهي اشتراكك يوم {expiresAt.ToString("dd/MM/yyyy", Inv)}. جدد الآن للحفاظ على عضويتك.",
        "Membership Expiring Soon",
        $"Your membership expires on {expiresAt.ToString("MMM dd, yyyy", Inv)}. Renew now to keep your access.");

    /// <summary>3,600, or 150.50 when there are piasters.</summary>
    private static string Money(decimal amount) =>
        amount.ToString(decimal.IsInteger(amount) ? "#,##0" : "#,##0.00", Inv);

    public static NotificationText PaymentReceived(decimal amount) => new(
        "تم استلام الدفعة",
        $"تم استلام دفعتك بقيمة {Money(amount)} جنيه.",
        "Payment Received",
        $"Your payment of {Money(amount)} EGP has been received.");

    public static NotificationText TrainerRated(int stars) => new(
        "تقييم جديد",
        $"حصلت على تقييم {ArabicCount.Stars(stars)}.",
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
