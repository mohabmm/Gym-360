using FluentValidation;

namespace GymApp.Modules.Identity.Application.Commands.AdminUsers;

internal sealed class CreateGymStaffCommandValidator : AbstractValidator<CreateGymStaffCommand>
{
    public CreateGymStaffCommandValidator()
    {
        RuleFor(x => x.GymId).NotEmpty();
        RuleFor(x => x.Email).NotEmpty().EmailAddress();
        // None: the server makes their first one.
        RuleFor(x => x.Password).MinimumLength(8).When(x => !string.IsNullOrWhiteSpace(x.Password));
        RuleFor(x => x.FirstName).NotEmpty().MaximumLength(100);
        RuleFor(x => x.LastName).NotEmpty().MaximumLength(100);
    }
}
