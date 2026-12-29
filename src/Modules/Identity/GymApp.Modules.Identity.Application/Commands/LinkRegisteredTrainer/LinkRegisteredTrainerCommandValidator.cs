using FluentValidation;

namespace GymApp.Modules.Identity.Application.Commands.LinkRegisteredTrainer;

internal sealed class LinkRegisteredTrainerCommandValidator : AbstractValidator<LinkRegisteredTrainerCommand>
{
    public LinkRegisteredTrainerCommandValidator()
    {
        RuleFor(x => x.GymId).NotEmpty();
        RuleFor(x => x.Contact).NotEmpty().MaximumLength(256);
    }
}
