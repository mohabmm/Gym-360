using FluentValidation;

namespace GymApp.Modules.Billing.Application.Commands.PackageTemplates;

internal sealed class DeletePackageTemplateCommandValidator : AbstractValidator<DeletePackageTemplateCommand>
{
    public DeletePackageTemplateCommandValidator()
    {
        RuleFor(x => x.GymId).NotEmpty();
        RuleFor(x => x.TemplateId).NotEmpty();
    }
}
