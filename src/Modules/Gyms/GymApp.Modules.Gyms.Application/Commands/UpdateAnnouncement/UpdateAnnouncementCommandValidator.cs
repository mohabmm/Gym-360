using FluentValidation;

namespace GymApp.Modules.Gyms.Application.Commands.UpdateAnnouncement;

internal sealed class UpdateAnnouncementCommandValidator : AbstractValidator<UpdateAnnouncementCommand>
{
    public UpdateAnnouncementCommandValidator()
    {
        RuleFor(x => x.Title).NotEmpty().MaximumLength(200).When(x => x.Title is not null);
        RuleFor(x => x.Content).NotEmpty().MaximumLength(5000).When(x => x.Content is not null);
    }
}
