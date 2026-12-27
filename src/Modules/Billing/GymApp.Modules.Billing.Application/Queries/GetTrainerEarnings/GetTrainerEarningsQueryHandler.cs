using GymApp.Common.Application.Abstractions;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Application.Time;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Application.DTOs;
using GymApp.Modules.Billing.Domain.Repositories;

namespace GymApp.Modules.Billing.Application.Queries.GetTrainerEarnings;

internal sealed class GetTrainerEarningsQueryHandler : IQueryHandler<GetTrainerEarningsQuery, TrainerEarningsSummaryDto>
{
    private readonly ITrainerEarningsRepository _earningsRepository;
    private readonly IDateTimeProvider _clock;

    public GetTrainerEarningsQueryHandler(ITrainerEarningsRepository earningsRepository, IDateTimeProvider clock)
    {
        _clock = clock;
        _earningsRepository = earningsRepository;
    }

    public async Task<Result<TrainerEarningsSummaryDto>> Handle(
        GetTrainerEarningsQuery request,
        CancellationToken cancellationToken)
    {
        var from = request.From is { } firstDay
            ? GymCalendar.StartOfDayUtc(firstDay)
            : GymCalendar.StartOfMonthUtc(_clock.UtcNow);

        var to = request.To is { } lastDay
            ? GymCalendar.EndOfDayUtc(lastDay)
            : _clock.UtcNow;

        var records = await _earningsRepository.GetByTrainerAsync(
            request.GymId,
            request.TrainerId,
            from,
            to,
            cancellationToken);

        var recordDtos = records
            .Select(r => new EarningsRecordDto(r.SessionId, r.MemberId, r.RateApplied, r.Currency, r.EarnedAt))
            .ToList();

        var summary = new TrainerEarningsSummaryDto(
            request.GymId,
            request.TrainerId,
            TotalSessions: records.Count,
            TotalEarningsEgp: records.Sum(r => r.RateApplied),
            Currency: "EGP",
            PeriodFrom: from,
            PeriodTo: to,
            Records: recordDtos);

        return Result.Success(summary);
    }
}
