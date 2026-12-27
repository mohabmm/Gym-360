using FluentValidation;

namespace GymApp.Modules.Gyms.Application.Commands.UpdateTrainerProfile;

internal sealed class UpdateTrainerProfileCommandValidator : AbstractValidator<UpdateTrainerProfileCommand>
{
    public UpdateTrainerProfileCommandValidator()
    {
        RuleFor(x => x.Bio).MaximumLength(2000);
        RuleForEach(x => x.Specializations).MaximumLength(100);
    }
}
