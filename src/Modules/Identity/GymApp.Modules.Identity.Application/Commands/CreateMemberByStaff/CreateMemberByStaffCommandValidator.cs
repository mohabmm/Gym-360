using FluentValidation;

namespace GymApp.Modules.Identity.Application.Commands.CreateMemberByStaff;

internal sealed class CreateMemberByStaffCommandValidator : AbstractValidator<CreateMemberByStaffCommand>
{
    public CreateMemberByStaffCommandValidator()
    {
        RuleFor(x => x.FirstName)
            .NotEmpty().WithMessage("First name is required.")
            .MaximumLength(100).WithMessage("First name cannot exceed 100 characters.");

        // One name is enough: asked for a second, the desk wrote the first one twice.
        RuleFor(x => x.LastName)
            .MaximumLength(100).WithMessage("Last name cannot exceed 100 characters.");

        RuleFor(x => x.Phone)
            .NotEmpty().WithMessage("Phone number is required.")
            .Must(p => p is null || p.Trim().Length >= 7).WithMessage("Phone number is too short.");

        // Members sign in to the Member app with their email, so it is required.
        RuleFor(x => x.Email)
            .NotEmpty().WithMessage("Email is required: the member signs in with it.")
            .EmailAddress().WithMessage("A valid email address is required.");

        // National ID optional; if supplied must be a 14-digit Egyptian NID.
        RuleFor(x => x.NationalId)
            .Must(id => id!.Trim().Length == 14 && id.Trim().All(char.IsDigit))
            .WithMessage("National ID must be exactly 14 digits.")
            .When(x => !string.IsNullOrWhiteSpace(x.NationalId));
    }
}
