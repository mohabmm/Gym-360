using FluentValidation;
using GymApp.Modules.Billing.Application.Commands.PackagePayments;

namespace GymApp.Modules.Billing.Application.Commands.PackageCorrections;

internal sealed class CancelPackageCommandValidator : AbstractValidator<CancelPackageCommand>
{
    public CancelPackageCommandValidator()
    {
        RuleFor(x => x.Package).NotNull().SetValidator(new PackageAtTheDeskValidator());
        RuleFor(x => x.Reason).NotEmpty().MaximumLength(CorrectionLimits.LongestReason);
        RuleFor(x => x.GivenBack!).SetValidator(new MoneyReceivedValidator()).When(x => x.GivenBack is not null);
    }
}

internal sealed class GivePackageMoneyBackCommandValidator : AbstractValidator<GivePackageMoneyBackCommand>
{
    public GivePackageMoneyBackCommandValidator()
    {
        RuleFor(x => x.Package).NotNull().SetValidator(new PackageAtTheDeskValidator());
        RuleFor(x => x.Money).NotNull().SetValidator(new MoneyReceivedValidator());
    }
}

internal sealed class CorrectPackagePriceCommandValidator : AbstractValidator<CorrectPackagePriceCommand>
{
    public CorrectPackagePriceCommandValidator()
    {
        RuleFor(x => x.Package).NotNull().SetValidator(new PackageAtTheDeskValidator());
        RuleFor(x => x.TotalPrice).GreaterThan(0).LessThanOrEqualTo(MoneyLimits.MaxPrice);
        RuleFor(x => x.Reason).NotEmpty().MaximumLength(CorrectionLimits.LongestReason);
    }
}

internal static class CorrectionLimits
{
    public const int LongestReason = 500;
}
