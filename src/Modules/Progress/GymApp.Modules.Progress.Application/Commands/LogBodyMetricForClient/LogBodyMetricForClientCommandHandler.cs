using GymApp.Modules.Progress.Application.Commands.Shared;
using GymApp.Modules.Billing.Shared;
using GymApp.Common.Application.Errors;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Progress.Application.Mappers;
using GymApp.Modules.Progress.Domain;
using GymApp.Modules.Progress.Domain.Enums;
using GymApp.Modules.Progress.Domain.ValueObjects;

namespace GymApp.Modules.Progress.Application.Commands.LogBodyMetricForClient;

internal sealed class LogBodyMetricForClientCommandHandler : ICommandHandler<LogBodyMetricForClientCommand, Guid>
{
    private readonly BodyMetricWriter _writer;
    private readonly IGymPlanService _planService;
    private readonly ITrainerAssignmentLookup _assignments;

    public LogBodyMetricForClientCommandHandler(
        BodyMetricWriter writer,
        IGymPlanService planService,
        ITrainerAssignmentLookup assignments)
    {
        _writer = writer;
        _planService = planService;
        _assignments = assignments;
    }

    public async Task<Result<Guid>> Handle(LogBodyMetricForClientCommand request, CancellationToken cancellationToken)
    {
        bool isEnabled = await _planService.IsFeatureEnabledAsync(
            request.GymId, "progress_tracking", cancellationToken);

        if (!isEnabled)
        {
            var currentPlan = await _planService.GetPlanCodeAsync(request.GymId, cancellationToken);
            return Result.Failure<Guid>(
                PlanErrors.FeatureNotAvailable("progress_tracking", currentPlan, "Pro"));
        }

        // pt.progress_measurements: a coach records measurements only for trainees with an
        // active package (trial included, so from session 1) with them.
        var clients = await _assignments.GetClientsForTrainerAsync(request.TrainerId, request.GymId, cancellationToken);
        if (!clients.Contains(request.ClientId))
            return Result.Failure<Guid>(ProgressErrors.NotClientOfTrainer);

        if (!Enum.TryParse<WeightUnit>(request.WeightUnit, true, out var weightUnit))
            weightUnit = WeightUnit.Kg;

        // The coach measures at the first check-in only (and may correct it that day); the member
        // logs the next ones from their app.
        if (!await _writer.IsFirstCheckInAsync(request.ClientId, request.GymId, request.Date, cancellationToken))
            return Result.Failure<Guid>(ProgressErrors.CoachFirstMeasurementOnly);

        return await _writer.SaveAsync(new BodyMetricEntryDetails
        {
            UserId = request.ClientId,
            GymId = request.GymId,
            Date = request.Date,
            Source = MetricSource.TrainerMeasured,
            LoggedBy = request.TrainerId,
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
