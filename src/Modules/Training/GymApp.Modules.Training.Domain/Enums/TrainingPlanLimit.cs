namespace GymApp.Modules.Training.Domain.Enums;

/// <summary>
/// How far a coach may go with a member's plan, and how long it lasts.
/// pt.starter_plan:
/// <see cref="Starter"/> — the first 3-day plan, before the staff unlock anything.
/// <see cref="OneWeek"/> / <see cref="ThirtyDays"/> — after a staff unlock of that length: a plan
/// from a template or ready program (one plan per unlock).
/// Plan lengths (pt.starter_plan off), chosen by the coach:
/// <see cref="WeekPlan"/> — one week, the default;
/// <see cref="ThreeDayPlan"/> — 3 days, needs pt.plan_three_days;
/// <see cref="FourWeekPlan"/> — 4 weeks, needs pt.plan_four_weeks.
/// <see cref="None"/> — plans saved before plan lengths: any plan, never ends by date.
/// </summary>
public enum TrainingPlanLimit
{
    None = 0,
    Starter = 1,
    OneWeek = 2,
    ThirtyDays = 3,
    ThreeDayPlan = 4,
    WeekPlan = 5,
    FourWeekPlan = 6
}
