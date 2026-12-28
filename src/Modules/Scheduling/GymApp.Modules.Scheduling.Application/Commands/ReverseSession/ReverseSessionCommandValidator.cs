using FluentValidation;

namespace GymApp.Modules.Scheduling.Application.Commands.ReverseSession;

internal sealed class ReverseSessionCommandValidator : AbstractValidator<ReverseSessionCommand>
{
    public ReverseSessionCommandValidator()
    {
        RuleFor(x => x.SessionId).NotEmpty();
        RuleFor(x => x.Reason).MaximumLength(500);
    }
}
