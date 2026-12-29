using GymApp.Common.Application.Messaging;
using GymApp.Modules.Training.Domain.Enums;

namespace GymApp.Modules.Training.Application.TrainingPlans.Plans;

/// <summary>
/// Gives <paramref name="TraineeId"/> a plan starting <paramref name="StartDate"/>, replacing their
/// active one. Built from scratch: send <paramref name="Content"/> only. From a template: send
/// <paramref name="TemplateId"/> alone to use it as is, or with <paramref name="Content"/> when the
/// coach changed it in the builder. Either way the plan is a copy; the template never changes.
/// <paramref name="Length"/>: 3 days, one week (default) or 4 weeks, when pt.starter_plan is off.
/// </summary>
public sealed record AssignTrainingPlanCommand(
    PlanActor Actor,
    Guid TraineeId,
    DateOnly StartDate,
    Guid? TemplateId,
    PlanContentInput? Content,
    PlanLength? Length = null) : ICommand<TrainingPlanDto>;

/// <param name="ExpectedVersion">The version the coach edited; a newer one on the server is a conflict.</param>
public sealed record UpdateTrainingPlanCommand(
    PlanActor Actor,
    Guid PlanId,
    int? ExpectedVersion,
    PlanContentInput Content) : ICommand<TrainingPlanDto>;

/// <summary>
/// Stops a trainee's active plan with none in its place: it was given to the wrong client, or its time
/// is over. It stays in the history with what they did of it. No notification.
/// </summary>
public sealed record StopTrainingPlanCommand(PlanActor Actor, Guid PlanId) : ICommand<Guid>;

/// <summary>Saves a trainee's plan as a new template (the plan itself is untouched).</summary>
public sealed record SavePlanAsTemplateCommand(
    PlanActor Actor,
    Guid PlanId,
    bool AsGymTemplate,
    string? Name,
    string? NameAr) : ICommand<PlanTemplateDto>;
