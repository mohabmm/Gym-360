using FluentValidation;

namespace GymApp.Modules.Billing.Application.Commands.MembershipPlans;

internal sealed class CreateMembershipPlanCommandValidator : AbstractValidator<CreateMembershipPlanCommand>
{
    public CreateMembershipPlanCommandValidator()
    {
        RuleFor(x => x.GymId).NotEmpty();
        RuleFor(x => x.Name).NotEmpty().MaximumLength(200);
        RuleFor(x => x.DurationDays).InclusiveBetween(1, 3650);
        RuleFor(x => x.Price).GreaterThanOrEqualTo(0).LessThanOrEqualTo(MoneyLimits.MaxPrice);
    }
}
