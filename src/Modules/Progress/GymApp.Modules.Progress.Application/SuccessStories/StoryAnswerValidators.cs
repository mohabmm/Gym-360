using FluentValidation;

namespace GymApp.Modules.Progress.Application.SuccessStories;

internal sealed class ModerateSuccessStoryCommandValidator : AbstractValidator<ModerateSuccessStoryCommand>
{
    /// <summary>A line to the member, shown in their notice.</summary>
    public const int LongestReason = 300;

    public ModerateSuccessStoryCommandValidator() => RuleFor(x => x.Reason).MaximumLength(LongestReason);
}

internal sealed class TakeDownSuccessStoryCommandValidator : AbstractValidator<TakeDownSuccessStoryCommand>
{
    public TakeDownSuccessStoryCommandValidator() =>
        RuleFor(x => x.Reason).MaximumLength(ModerateSuccessStoryCommandValidator.LongestReason);
}
