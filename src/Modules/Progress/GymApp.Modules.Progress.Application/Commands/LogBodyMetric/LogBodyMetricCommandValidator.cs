using FluentValidation;
using GymApp.Modules.Progress.Application.Commands.Shared;
using GymApp.Modules.Progress.Domain.Enums;

namespace GymApp.Modules.Progress.Application.Commands.LogBodyMetric;

internal sealed class LogBodyMetricCommandValidator : AbstractValidator<LogBodyMetricCommand>
{
    public LogBodyMetricCommandValidator()
    {
        RuleFor(x => x.UserId).NotEmpty();
        RuleFor(x => x.GymId).NotEmpty();
        RuleFor(x => x.LoggedBy).NotEmpty();
        RuleFor(x => x.Source).NotEmpty();
        RuleFor(x => x.Source).Must(source => ProgressNames.Read<MetricSource>(source) is not null)
            .WithMessage("The source must be SelfReported, TrainerMeasured or InBodyScan.");
        Include(new BodyMetricReadingValidator());
    }
}
