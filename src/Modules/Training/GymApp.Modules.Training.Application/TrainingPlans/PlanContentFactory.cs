using GymApp.Common.Domain;
using GymApp.Modules.Training.Domain.Enums;
using GymApp.Modules.Training.Domain.Errors;
using GymApp.Modules.Training.Domain.ValueObjects;

namespace GymApp.Modules.Training.Application.TrainingPlans;

internal static class PlanContentFactory
{
    public static Result<PlanContent> From(PlanContentInput? input)
    {
        if (input is null)
            return Result.Failure<PlanContent>(TrainingPlanErrors.InvalidDocument("The plan is empty."));
        if (!Enum.TryParse<PlanGoal>(input.Goal, ignoreCase: true, out var goal) || !Enum.IsDefined(goal))
            return Result.Failure<PlanContent>(TrainingPlanErrors.InvalidDocument("Unknown goal."));
        if (input.Document?.Weeks is null)
            return Result.Failure<PlanContent>(TrainingPlanErrors.InvalidDocument("The plan has no weeks."));
        var document = input.RepeatWeekOneForWeeks is { } weeks
            ? input.Document.CopyFirstWeekToAll(Math.Clamp(weeks, 1, PlanDocumentRules.MaxWeeks))
            : input.Document;
        return PlanContent.Create(new PlanContent
        {
            Name = input.Name ?? string.Empty,
            NameAr = input.NameAr,
            Goal = goal,
            GoalText = input.GoalText,
            Document = document
        });
    }

    /// <summary>Same content under another name (save-as-template, duplicate).</summary>
    public static Result<PlanContent> Renamed(PlanContent content, string? name, string? nameAr)
    {
        if (string.IsNullOrWhiteSpace(name))
            return Result.Success(content);
        var renamed = content with { Name = name.Trim(), NameAr = string.IsNullOrWhiteSpace(nameAr) ? null : nameAr.Trim() };
        return Math.Max(renamed.Name.Length, renamed.NameAr?.Length ?? 0) <= PlanDocumentRules.MaxNameLength
            ? Result.Success(renamed)
            : Result.Failure<PlanContent>(TrainingPlanErrors.InvalidDocument(
                $"The plan's name is at most {PlanDocumentRules.MaxNameLength} characters."));
    }

    /// <summary>"Name (2)", with a long name cut so the copy's name still fits.</summary>
    public static string CopyName(string name)
    {
        const string suffix = " (2)";
        var room = PlanDocumentRules.MaxNameLength - suffix.Length;
        return (name.Length > room ? name[..room] : name) + suffix;
    }
}
