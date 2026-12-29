using GymApp.Common.Application.Messaging;
using GymApp.Common.Application.Time;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Application.DTOs;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Domain.Repositories;

namespace GymApp.Modules.Billing.Application.Queries.Revenue;

internal sealed class GetRevenueByTrainerQueryHandler : IQueryHandler<GetRevenueByTrainerQuery, List<TrainerRevenueDto>>
{
    private readonly IPaymentRepository _paymentRepository;
    private readonly ISessionPackageRepository _packageRepository;

    public GetRevenueByTrainerQueryHandler(
        IPaymentRepository paymentRepository,
        ISessionPackageRepository packageRepository)
    {
        _paymentRepository = paymentRepository;
        _packageRepository = packageRepository;
    }

    public async Task<Result<List<TrainerRevenueDto>>> Handle(GetRevenueByTrainerQuery request, CancellationToken cancellationToken)
    {
        var from = GymCalendar.StartOfDayUtc(request.From);
        var to = GymCalendar.EndOfDayUtc(request.To);

        var payments = await _paymentRepository.GetByGymIdAsync(
            request.GymId, from, to, 1, int.MaxValue, cancellationToken);
        var trainerOfPackage = (await _packageRepository.GetByGymAsync(request.GymId, cancellationToken))
            .ToDictionary(p => p.Id, p => p.SoldWith);

        // A package payment references the package it paid for. This used to group by that
        // package id and call it the trainer, so every package came back as its own "trainer".
        var trainerRevenue = payments
            .Where(p => p.Purpose == PaymentPurpose.SessionPackage && p.Status == PaymentStatus.Completed)
            .Where(p => p.ReferenceId.HasValue && trainerOfPackage.ContainsKey(p.ReferenceId.Value))
            .GroupBy(p => trainerOfPackage[p.ReferenceId!.Value])
            .Select(g => new TrainerRevenueDto(
                g.Key,
                g.Count(p => !p.IsGivenBack),
                g.Sum(p => p.Amount.Amount),
                "EGP"))
            .ToList();

        return Result.Success(trainerRevenue);
    }
}
