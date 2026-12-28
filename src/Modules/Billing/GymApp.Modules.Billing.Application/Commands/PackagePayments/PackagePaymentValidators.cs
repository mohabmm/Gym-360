using FluentValidation;

namespace GymApp.Modules.Billing.Application.Commands.PackagePayments;

internal sealed class PackageAtTheDeskValidator : AbstractValidator<PackageAtTheDesk>
{
    public PackageAtTheDeskValidator()
    {
        RuleFor(x => x.GymId).NotEmpty();
        RuleFor(x => x.PackageId).NotEmpty();
        RuleFor(x => x.StaffId).NotEmpty();
    }
}

internal sealed class MoneyReceivedValidator : AbstractValidator<MoneyReceived>
{
    public MoneyReceivedValidator()
    {
        RuleFor(x => x.PaymentId).NotEmpty();
        RuleFor(x => x.Amount).GreaterThan(0).LessThanOrEqualTo(MoneyLimits.MaxPrice);
        RuleFor(x => x.PaymentMethod).NotEmpty();
    }
}

internal sealed class ReceivePackageMoneyCommandValidator : AbstractValidator<ReceivePackageMoneyCommand>
{
    public ReceivePackageMoneyCommandValidator()
    {
        RuleFor(x => x.Package).NotNull().SetValidator(new PackageAtTheDeskValidator());
        RuleFor(x => x.Money).NotNull().SetValidator(new MoneyReceivedValidator());
    }
}

internal sealed class CorrectPackagePaymentCommandValidator : AbstractValidator<CorrectPackagePaymentCommand>
{
    private const int LongestReason = 500;

    public CorrectPackagePaymentCommandValidator()
    {
        RuleFor(x => x.Package).NotNull().SetValidator(new PackageAtTheDeskValidator());
        RuleFor(x => x.PaymentId).NotEmpty();
        RuleFor(x => x.Reason).NotEmpty().MaximumLength(LongestReason);
        RuleFor(x => x.Instead!).SetValidator(new MoneyReceivedValidator()).When(x => x.Instead is not null);
    }
}
