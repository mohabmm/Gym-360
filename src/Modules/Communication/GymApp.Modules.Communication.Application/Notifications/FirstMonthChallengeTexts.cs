using System.Globalization;
using GymApp.Modules.Communication.Domain.ValueObjects;

namespace GymApp.Modules.Communication.Application.Notifications;

/// <summary>mem.first_month_challenge wording, Arabic first (Egyptian, as the gym floor speaks).</summary>
internal static class FirstMonthChallengeTexts
{
    private static readonly CultureInfo Inv = CultureInfo.InvariantCulture;

    public static NotificationText ForTrainee(int count, string rewardAr, string rewardEn) => new(
        "مبروك! كسبت تحدي الشهر الأول 🎉",
        $"خلّصت {count.ToString(Inv)} تمرين في أول شهر. مكافأتك: {rewardAr}. ميعادها بالاتفاق مع الاستقبال أو الكابتن.",
        "Congratulations! You won the first-month challenge 🎉",
        $"You finished {count.ToString(Inv)} workouts in your first month. Your reward: {rewardEn}. Ask the desk or your coach to book it.");

    public static NotificationText ForCoach(string memberName, int count) => new(
        $"تحدي الشهر الأول: {memberName} 🎉",
        $"{count.ToString(Inv)} تمرين في أول شهر. وقت حصة المتابعة: قياسات جديدة وجدول الشهر الجاي.",
        $"{memberName} won the first-month challenge",
        $"{count.ToString(Inv)} workouts in the first month. Agree on the follow-up session with them: new measurements and next month's plan.");

    public static NotificationText ForDesk(string memberName, string rewardAr, string rewardEn) => new(
        $"مكافأة الشهر الأول لـ {memberName}",
        $"المكافأة: {rewardAr}. بعد التسليم تتعلّم \"اتسلمت\" في قائمة المكافآت.",
        $"{memberName} earned the first-month reward",
        $"Reward: {rewardEn}. Tick \"delivered\" in the rewards list once they have it.");
}
