using FluentValidation;

namespace GymApp.Modules.Nutrition.Application.Diets;

internal sealed class CreateDietTemplateCommandValidator : AbstractValidator<CreateDietTemplateCommand>
{
    public CreateDietTemplateCommandValidator() => RuleFor(x => x.Diet).NotNull().SetValidator(new WrittenDietValidator());
}

internal sealed class ChangeDietTemplateCommandValidator : AbstractValidator<ChangeDietTemplateCommand>
{
    public ChangeDietTemplateCommandValidator() => RuleFor(x => x.Diet).NotNull().SetValidator(new WrittenDietValidator());
}

internal sealed class ShareDietTemplateCommandValidator : AbstractValidator<ShareDietTemplateCommand>
{
    private const int MaxClients = 200;

    public ShareDietTemplateCommandValidator()
    {
        RuleFor(x => x.Clients).NotEmpty();
        RuleFor(x => x.Clients)
            .Must(clients => clients.Count <= MaxClients && clients.DistinctBy(c => c.ClientId).Count() == clients.Count)
            .When(x => x.Clients is not null)
            .WithMessage($"Choose up to {MaxClients} clients, each once.");
        RuleForEach(x => x.Clients).ChildRules(client => client.RuleFor(c => c.ClientId).NotEmpty());
    }
}
