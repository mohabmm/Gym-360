using GymApp.Modules.Progress.Application.Commands.Shared;
using GymApp.Modules.Billing.Shared;
using GymApp.Common.Application.Errors;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Progress.Application.Mappers;
using GymApp.Modules.Progress.Domain;
using GymApp.Modules.Progress.Domain.Enums;
using GymApp.Modules.Progress.Domain.ValueObjects;

namespace GymApp.Modules.Progress.Application.Commands.LogBodyMetric;

internal sealed class LogBodyMetricCommandHandler : ICommandHandler<LogBodyMetricCommand, Guid>
{
    private readonly BodyMetricWriter _writer;
    private readonly IGymPlanService _planService;

    public LogBodyMetricCommandHandler(BodyMetricWriter writer, IGymPlanService planService)
    {
        _writer = writer;
        _planService = planService;
    }

    public async Task<Result<Guid>> Handle(LogBodyMetricCommand request, CancellationToken cancellationToken)
    {
        bool isEnabled = await _planService.IsFeatureEnabledAsync(
            request.GymId, "progress_tracking", cancellationToken);

        if (!isEnabled)
        {
            var currentPlan = await _planService.GetPlanCodeAsync(request.GymId, cancellationToken);
            return Result.Failure<Guid>(
                PlanErrors.FeatureNotAvailable("progress_tracking", currentPlan, "Pro"));
        }

        if (!Enum.TryParse<WeightUnit>(request.WeightUnit, true, out var weightUnit))
            weightUnit = WeightUnit.Kg;

        if (!Enum.TryParse<MetricSource>(request.Source, true, out var source))
            source = MetricSource.SelfReported;

        // One entry per day: a second save that day replaces the first (latest wins).
        return await _writer.SaveAsync(new BodyMetricEntryDetails
        {
            UserId = request.UserId,
            GymId = request.GymId,
            Date = request.Date,
            Source = source,
            LoggedBy = request.LoggedBy,
            Reading = new BodyMetricReading
            {
                Weight = request.Weight,
                WeightUnit = weightUnit,
                BodyFatPercentage = request.BodyFatPercentage,
                Measurements = ProgressMapper.ToDomain(request.Measurements),
                Notes = request.Notes
            }
        }, cancellationToken);
    }
}
