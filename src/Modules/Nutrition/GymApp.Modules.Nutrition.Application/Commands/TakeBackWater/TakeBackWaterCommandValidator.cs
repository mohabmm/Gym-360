using FluentValidation;

namespace GymApp.Modules.Nutrition.Application.Commands.TakeBackWater;

internal sealed class TakeBackWaterCommandValidator : AbstractValidator<TakeBackWaterCommand>
{
    public TakeBackWaterCommandValidator()
    {
        RuleFor(x => x.UserId).NotEmpty();
        RuleFor(x => x.EntryId).NotEmpty();
    }
}
