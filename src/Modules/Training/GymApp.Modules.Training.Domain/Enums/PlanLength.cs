namespace GymApp.Modules.Training.Domain.Enums;

/// <summary>
/// The length a coach picks for a plan when pt.starter_plan is off. <see cref="OneWeek"/> is always
/// allowed; <see cref="ThreeDays"/> needs pt.plan_three_days and <see cref="FourWeeks"/> needs
/// pt.plan_four_weeks.
/// </summary>
public enum PlanLength
{
    OneWeek = 0,
    ThreeDays = 1,
    FourWeeks = 2
}
