using FluentValidation;

namespace GymApp.Modules.Communication.Application.Commands.RemoveDeviceToken;

internal sealed class RemoveDeviceTokenCommandValidator : AbstractValidator<RemoveDeviceTokenCommand>
{
    public RemoveDeviceTokenCommandValidator()
    {
        RuleFor(x => x.UserId).NotEmpty();
        RuleFor(x => x.Token).NotEmpty().MaximumLength(512);
    }
}
