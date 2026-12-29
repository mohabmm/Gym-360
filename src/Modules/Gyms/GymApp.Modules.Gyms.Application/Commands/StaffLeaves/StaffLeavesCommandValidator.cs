using FluentValidation;

namespace GymApp.Modules.Gyms.Application.Commands.StaffLeaves;

internal sealed class StaffLeavesCommandValidator : AbstractValidator<StaffLeavesCommand>
{
    public StaffLeavesCommandValidator()
    {
        RuleFor(x => x.GymId).NotEmpty();
        RuleFor(x => x.UserId).NotEmpty();
    }
}
