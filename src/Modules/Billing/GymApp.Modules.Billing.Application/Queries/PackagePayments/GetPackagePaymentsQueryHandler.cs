using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Application.Services;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Errors;
using GymApp.Modules.Identity.Shared;

namespace GymApp.Modules.Billing.Application.Queries.PackagePayments;

internal sealed class GetPackagePaymentsQueryHandler
    : IQueryHandler<GetPackagePaymentsQuery, IReadOnlyList<PackagePaymentDto>>
{
    private readonly PackageTill _till;
    private readonly IUserDisplayLookup _users;

    public GetPackagePaymentsQueryHandler(PackageTill till, IUserDisplayLookup users)
    {
        _till = till;
        _users = users;
    }

    public async Task<Result<IReadOnlyList<PackagePaymentDto>>> Handle(
        GetPackagePaymentsQuery request, CancellationToken cancellationToken)
    {
        var account = await _till.OpenAsync(request.GymId, request.PackageId, cancellationToken);
        if (account is null)
            return Result.Failure<IReadOnlyList<PackagePaymentDto>>(BillingErrors.PackageNotFound);

        var staff = await _users.GetDisplayNamesAsync(
            account.Payments.SelectMany(p => new[] { p.RecordedBy, p.VoidedBy ?? p.RecordedBy }).Distinct(), cancellationToken);
        string? NameOf(Guid? id) => id is { } known ? staff.GetValueOrDefault(known)?.FullName : null;

        IReadOnlyList<PackagePaymentDto> history = account.Payments
            .OrderByDescending(p => p.PaidAt ?? p.CreatedAt)
            .Select(p => ToDto(p, NameOf))
            .ToList();
        return Result.Success(history);
    }

    private static PackagePaymentDto ToDto(Payment p, Func<Guid?, string?> nameOf) => new()
    {
        Id = p.Id,
        Amount = p.Amount.Amount,
        Currency = p.Amount.Currency,
        PaymentMethod = p.PaymentMethod.ToString(),
        Status = p.Status.ToString(),
        IsGivenBack = p.IsGivenBack,
        PaidAt = p.PaidAt,
        RecordedByName = nameOf(p.RecordedBy),
        VoidReason = p.VoidReason,
        VoidedAt = p.VoidedAt,
        VoidedByName = nameOf(p.VoidedBy),
    };
}
