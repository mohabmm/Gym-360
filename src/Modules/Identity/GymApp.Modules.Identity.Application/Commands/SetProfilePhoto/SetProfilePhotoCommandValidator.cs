using FluentValidation;

namespace GymApp.Modules.Identity.Application.Commands.SetProfilePhoto;

internal sealed class SetProfilePhotoCommandValidator : AbstractValidator<SetProfilePhotoCommand>
{
    public SetProfilePhotoCommandValidator()
    {
        RuleFor(x => x.UserId).NotEmpty();
        RuleFor(x => x.GymId).NotEmpty();
    }
}
