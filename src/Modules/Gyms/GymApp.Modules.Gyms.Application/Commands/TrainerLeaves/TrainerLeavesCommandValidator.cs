using FluentValidation;

namespace GymApp.Modules.Gyms.Application.Commands.TrainerLeaves;

internal sealed class TrainerLeavesCommandValidator : AbstractValidator<TrainerLeavesCommand>
{
    public TrainerLeavesCommandValidator()
    {
        RuleFor(x => x.GymId).NotEmpty();
        RuleFor(x => x.TrainerId).NotEmpty();
        RuleFor(x => x.Clients).NotNull();
        RuleFor(x => x.Clients.Named)
            .Must(named => named is null || named.Select(c => c?.MemberId).Distinct().Count() == named.Count)
            .When(x => x.Clients is not null)
            .WithMessage("Each client goes to one coach.");
    }
}
