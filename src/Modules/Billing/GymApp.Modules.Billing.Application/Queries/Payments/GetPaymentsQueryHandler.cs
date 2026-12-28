using GymApp.Common.Application.Messaging;
using GymApp.Common.Application.Time;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Application.DTOs;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Identity.Shared;

namespace GymApp.Modules.Billing.Application.Queries.Payments;

internal sealed class GetPaymentsQueryHandler : IQueryHandler<GetPaymentsQuery, PagedResponse<PaymentDto>>
{
    // The staff app's home page asks for the month's payments in one page of 500.
    private const int MaxPageSize = 500;

    private readonly IPaymentRepository _paymentRepository;
    private readonly IUserDisplayLookup _userDisplayLookup;

    public GetPaymentsQueryHandler(
        IPaymentRepository paymentRepository,
        IUserDisplayLookup userDisplayLookup)
    {
        _paymentRepository = paymentRepository;
        _userDisplayLookup = userDisplayLookup;
    }

    public async Task<Result<PagedResponse<PaymentDto>>> Handle(GetPaymentsQuery request, CancellationToken cancellationToken)
    {
        var from = request.From is { } firstDay ? GymCalendar.StartOfDayUtc(firstDay) : DateTime.MinValue;
        var to = request.To is { } lastDay ? GymCalendar.EndOfDayUtc(lastDay) : DateTime.MaxValue;

        var window = PageWindow.Create(request.Page, request.PageSize, MaxPageSize);
        var payments = await _paymentRepository.GetByGymIdAsync(
            request.GymId, from, to, window.Page, window.PageSize, cancellationToken);
        var totalCount = await _paymentRepository.CountByGymIdAsync(request.GymId, from, to, cancellationToken);

        // payment.MemberId is the trainee's Identity user id (see RecordPaymentCommand /
        // GymMembershipChecker), so the cross-tenant Identity directory resolves names.
        var names = await _userDisplayLookup.GetDisplayNamesAsync(
            payments.Select(p => p.MemberId), cancellationToken);

        var dtos = payments.Select(p => new PaymentDto(
            p.Id,
            p.GymId,
            p.MemberId,
            p.Amount.Amount,
            p.Amount.Currency,
            p.PaymentMethod.ToString(),
            p.Purpose.ToString(),
            p.ReferenceId,
            p.Status.ToString(),
            p.ReceiptNumber,
            p.RecordedBy,
            p.VoidReason,
            p.PaidAt,
            p.CreatedAt,
            names.TryGetValue(p.MemberId, out var d) ? d.FullName : null)).ToList();

        return Result.Success(window.ToResponse(dtos, totalCount));
    }
}
