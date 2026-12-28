using GymApp.Modules.Communication.Domain.ValueObjects;

namespace GymApp.Modules.Communication.Application.Notifications;

/// <summary>pt.starter_plan notification wording for the coach, Arabic first.</summary>
internal static class StarterPlanTexts
{
    public static NotificationText ProgramsUnlocked(string memberName, int lengthDays) => lengthDays >= 30
        ? new(
            "اتفتح لك برنامج 30 يوم ✅",
            $"برنامج 30 يوم لـ {memberName} من القوالب أو البرامج الجاهزة، ومعاه الأكل.",
            "30-day program unlocked ✅",
            $"Give {memberName} a 30-day program from the templates or ready programs, with a diet.")
        : new(
            "اتفتح لك برنامج أسبوع ✅",
            $"{memberName}: وقت الرجوع للجيم. برنامج أسبوع من القوالب أو البرامج الجاهزة، ومعاه الأكل.",
            "One-week program unlocked ✅",
            $"{memberName} needs to come back: give them one week from the templates or ready programs, with a diet.");
}
