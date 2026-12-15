using FluentValidation;

namespace GymApp.Modules.Identity.Application.Commands.UpdateMemberByStaff;

internal sealed class UpdateMemberByStaffCommandValidator : AbstractValidator<UpdateMemberByStaffCommand>
{
    public UpdateMemberByStaffCommandValidator()
    {
        RuleFor(x => x.GymId).NotEmpty();
        RuleFor(x => x.MemberId).NotEmpty();
        RuleFor(x => x.FirstName).NotEmpty().MaximumLength(100).When(x => x.FirstName is not null);
        RuleFor(x => x.LastName).NotEmpty().MaximumLength(100).When(x => x.LastName is not null);
    }
}
