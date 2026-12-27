using FluentValidation;

namespace GymApp.Modules.Billing.Application.Commands.PackageTemplates;

internal sealed class UpdatePackageTemplateCommandValidator : AbstractValidator<UpdatePackageTemplateCommand>
{
    public UpdatePackageTemplateCommandValidator()
    {
        RuleFor(x => x.TemplateId).NotEmpty();
        When(x => x.SessionCount.HasValue, () =>
            RuleFor(x => x.SessionCount!.Value).GreaterThan(0).LessThanOrEqualTo(MoneyLimits.MaxSessions));
        When(x => x.PricePerSession.HasValue, () =>
            RuleFor(x => x.PricePerSession!.Value).GreaterThanOrEqualTo(0).LessThanOrEqualTo(MoneyLimits.MaxPricePerSession));
        When(x => x.TotalPrice.HasValue, () =>
            RuleFor(x => x.TotalPrice!.Value).GreaterThanOrEqualTo(0).LessThanOrEqualTo(MoneyLimits.MaxPrice));
        RuleFor(x => x.ValidityDays).InclusiveBetween(1, PackageTemplateRules.MaxValidityDays).When(x => x.ValidityDays.HasValue);
        When(x => !string.IsNullOrEmpty(x.Name), () =>
            RuleFor(x => x.Name!).MaximumLength(200));
    }
}
