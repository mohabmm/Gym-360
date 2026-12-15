using FluentValidation;

namespace GymApp.Modules.Billing.Application.Commands.PackageTemplates;

internal sealed class CreatePackageTemplateCommandValidator : AbstractValidator<CreatePackageTemplateCommand>
{
    public CreatePackageTemplateCommandValidator()
    {
        RuleFor(x => x.GymId).NotEmpty();
        RuleFor(x => x.Name).NotEmpty().MaximumLength(200);
        RuleFor(x => x.SessionCount).GreaterThan(0);
        RuleFor(x => x.PricePerSession).GreaterThan(0);
        RuleFor(x => x.TotalPrice!.Value).GreaterThan(0).When(x => x.TotalPrice.HasValue);
        RuleFor(x => x.ValidityDays).InclusiveBetween(1, PackageTemplateRules.MaxValidityDays).When(x => x.ValidityDays.HasValue);
    }
}
