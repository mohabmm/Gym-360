using GymApp.Modules.Billing.IntegrationEvents;
using GymApp.Modules.Communication.Application.Notifications;
using GymApp.Modules.Communication.Domain.ValueObjects;
using GymApp.Modules.Nutrition.IntegrationEvents;
using GymApp.Modules.Scheduling.IntegrationEvents;

namespace GymApp.Tests.Application.Communication;

/// <summary>
/// Nobody asks the app whether someone is a man or a woman, so a notice never says «أنهى سارة» or
/// «سجّل كابتن نهى»: what happened is said without a verb or a pronoun for the person.
/// </summary>
public sealed class NoticesAreForMenAndWomenTests
{
    private const string Member = "سارة محمود";
    private const string Coach = "نهى عادل";

    /// <summary>Words that fit only a man, as they stood in the old texts.</summary>
    private static readonly string[] OnlyForAMan =
    {
        " أنهى ", " أفاد ", " أرسل ", " جهّز ", " عدّل ", "سجّل ", "شارك ", "كسب ", "خلّص ", "اختار ", "مهتم", "محتاج ", "مستني ", "بيفكّرك",
        " معه ", " معاه ", " له ", "ادّيله", "يستلمها", "تواصل معه", "مازال", "تقدر ", "اضغط",
    };

    private static readonly SessionTakenBack TakenBackByTheDesk = new(ByCoach: false, new DateOnly(2026, 12, 27), "اليوم غلط");

    private static MealPlanAssignedIntegrationEvent Diet(bool isEdit) =>
        new(Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid(), "تنشيف", 1800, isEdit);

    // The rest of its package may have been cancelled: then no session goes back to it.
    [Fact]
    public void A_session_taken_back_is_said_not_to_count_never_to_be_back_in_a_package()
    {
        var notices = new[]
        {
            SessionObjectionTexts.SessionReversedForMember(),
            SessionNoticeTexts.SessionTakenBackForMember(Coach, TakenBackByTheDesk),
            SessionNoticeTexts.SessionTakenBackForCoach(Member, TakenBackByTheDesk),
        };

        notices.Should().AllSatisfy(n =>
        {
            n.BodyAr.Should().Contain("مش محسوبة").And.NotContain("رجعت ل");
            n.BodyEn.Should().Contain("does not count").And.NotContain("returned");
        });
    }

    public static IEnumerable<object[]> Notices() => new NotificationText[]
    {
        MemberLeftTexts.ForDesk(Member, ("3 حصص", "3 sessions")),
        MemberLeftTexts.ForCoach(Member),
        PtNotificationTexts.RenewalReminderForMember(Coach, 3),
        PtNotificationTexts.RenewalReminderForStaff(Member, 1),
        PtNotificationTexts.PackageFinishedForMember(Coach),
        PtNotificationTexts.PackageFinishedForCoach(Member),
        PtNotificationTexts.PackageFinishedForDesk(Member),
        PtNotificationTexts.TrialLastSession(Member),
        PtNotificationTexts.TrialFinished(Member),
        SessionNoticeTexts.SessionRecapReady(Coach),
        SessionNoticeTexts.SessionConfirmRequest(Coach),
        SessionObjectionTexts.SessionDisputedForCoach(Member),
        SessionObjectionTexts.SessionDisputed(Member),
        SessionObjectionTexts.SessionDisputeTakenBack(Member),
        SessionObjectionTexts.SessionReversedForMember(),
        SessionObjectionTexts.SessionReversedForCoach(Member),
        SessionObjectionTexts.SessionKeptForMember(),
        SessionObjectionTexts.SessionKeptForCoach(Member),
        SessionNoticeTexts.SessionTakenBackForMember(Coach, TakenBackByTheDesk),
        SessionNoticeTexts.SessionTakenBackForMember(Coach, TakenBackByTheDesk with { ByCoach = true }),
        SessionNoticeTexts.SessionTakenBackForCoach(Member, TakenBackByTheDesk),
        PackageCancelledTexts.ForMember(Coach, new SessionsCancelled(7, 3, 1400m)),
        PackageCancelledTexts.ForCoach(Member, new SessionsCancelled(7, 3, 1400m)),
        PtConversionTexts.RecapForMember(Coach),
        PtConversionTexts.InterestForStaff(Member, 8, "باقة 8 حصص"),
        PtConversionTexts.InterestForStaff(Member, null),
        PtConversionTexts.TrialFinishedForMember(Coach),
        PtConversionTexts.FollowUpDay3ForMember(Coach),
        PtConversionTexts.LastChanceForMember(Coach),
        PackageOpenedTexts.ForMember(Coach, isTrial: false, 12),
        PackageOpenedTexts.ForCoach(Member, new OpenedPackage(IsTrial: true, 2, IsAlreadyTheirClient: false, WithStarterPlan: true)),
        TrainingPlanTexts.Assigned(Coach, "فول بادي"),
        TrainingPlanTexts.Updated(Coach, "فول بادي"),
        TrainingPlanTexts.Nudge(Coach, null),
        MealPlanTexts.For(Coach, Diet(isEdit: false)),
        MealPlanTexts.For(Coach, Diet(isEdit: true)),
        SuccessStoryTexts.SubmittedForStaff(Member),
        SuccessStoryTexts.ApprovedForMember(),
        SuccessStoryTexts.RejectedForMember(),
        VoiceReportTexts.ForMember(Coach),
        MemberNewsTexts.NoteAfterSession(Member),
        MemberNewsTexts.GoalChanged(Member),
        FirstMonthChallengeTexts.ForTrainee(12, "تيشيرت", "T-shirt"),
        FirstMonthChallengeTexts.ForCoach(Member, 12),
        FirstMonthChallengeTexts.ForDesk(Member, "تيشيرت", "T-shirt"),
        StarterPlanTexts.ProgramsUnlocked(Member, 7),
        AccountTexts.NewPasswordFromReception(new DateTime(2026, 12, 28, 21, 0, 0, DateTimeKind.Utc)),
        NotificationTexts.WorkoutAssigned("Push"),
        NotificationTexts.SessionBooked(new DateTime(2026, 12, 28)),
    }.Select(text => new object[] { $"{text.TitleAr} · {text.BodyAr}" });

    [Theory]
    [MemberData(nameof(Notices))]
    public void It_reads_the_same_about_a_woman(string notice) =>
        OnlyForAMan.Where(word => $" {notice}".Contains(word, StringComparison.Ordinal)).Should().BeEmpty(notice);

    // He only trains with his coach: a notice about the plan is about the next session together.
    [Fact]
    public void A_new_plan_points_to_the_next_session_with_the_coach_and_not_to_training_today()
    {
        var notice = TrainingPlanTexts.Assigned(Coach, "فول بادي").BodyAr;

        notice.Should().Contain("شوف هتعملوا إيه سوا الحصة الجاية").And.NotContain("النهارده");
    }

    [Fact]
    public void The_last_reminder_after_a_trial_says_nothing_untrue()
    {
        var notice = PtConversionTexts.LastChanceForMember(Coach);

        (notice.BodyAr + notice.BodyEn).Should().NotContain("يحجز").And.NotContain("keeping a spot");
    }

    // The page a finished trial opens has no "I'm interested" button, and «باقة «باقة 8 حصص» (8 حصص)» said it all twice.
    [Fact]
    public void A_notice_names_no_button_that_is_not_there_and_nothing_twice()
    {
        PtConversionTexts.TrialFinishedForMember(Coach).BodyAr.Should().NotContain("مهتم");
        PtConversionTexts.InterestForStaff(Member, 8, "باقة 8 حصص").BodyAr.Should().Be("المطلوب: «باقة 8 حصص». باقي مكالمة لإتمام الاشتراك.");
        PtConversionTexts.InterestForStaff(Member, 8, "الباقة الفضية").BodyAr.Should().Contain("«الباقة الفضية» (8 حصص)");
    }
}
