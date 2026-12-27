using FluentValidation;

namespace GymApp.Modules.Gyms.Application.Commands.UpdateMember;

internal sealed class UpdateMemberCommandValidator : AbstractValidator<UpdateMemberCommand>
{
    public UpdateMemberCommandValidator()
    {
        RuleFor(x => x.GymId).NotEmpty();
        RuleFor(x => x.MemberId).NotEmpty();
        // First and family name are kept apart, 100 letters each.
        RuleFor(x => x.Name)
            .Must(name => name!.Trim().Split(' ', 2).All(part => part.Length <= 100))
            .When(x => x.Name is not null)
            .WithMessage("The name is too long.");
        RuleFor(x => x.Section).MaximumLength(60);
    }
}
