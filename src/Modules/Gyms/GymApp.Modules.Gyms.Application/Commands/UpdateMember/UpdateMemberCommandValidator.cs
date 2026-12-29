using FluentValidation;
using GymApp.Common.Application.Text;

namespace GymApp.Modules.Gyms.Application.Commands.UpdateMember;

internal sealed class UpdateMemberCommandValidator : AbstractValidator<UpdateMemberCommand>
{
    private const int LongestName = 100;

    public UpdateMemberCommandValidator()
    {
        RuleFor(x => x.GymId).NotEmpty();
        RuleFor(x => x.MemberId).NotEmpty();
        // First and family name are kept apart, 100 letters each.
        RuleFor(x => x.Name)
            .Must(name => PersonName.Split(name!) is { First.Length: <= LongestName, Last.Length: <= LongestName })
            .When(x => x.Name is not null)
            .WithMessage("The name is too long.");
        RuleFor(x => x.FirstName).MaximumLength(LongestName);
        RuleFor(x => x.LastName).MaximumLength(LongestName);
        RuleFor(x => x.Section).MaximumLength(60);
    }
}
