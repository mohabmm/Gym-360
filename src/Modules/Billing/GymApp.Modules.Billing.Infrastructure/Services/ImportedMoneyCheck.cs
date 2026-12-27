using GymApp.Modules.Billing.Infrastructure.Data;
using GymApp.Modules.Billing.Shared;
using Microsoft.EntityFrameworkCore;

namespace GymApp.Modules.Billing.Infrastructure.Services;

internal sealed class ImportedMoneyCheck : IImportedMoneyCheck
{
    private readonly BillingDbContext _dbContext;

    public ImportedMoneyCheck(BillingDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<IReadOnlyList<RecordedPayment>> PaymentsWithReceiptsAsync(
        IReadOnlyCollection<string> receiptNumbers, CancellationToken cancellationToken = default) =>
        await _dbContext.Payments
            .AsNoTracking()
            .Where(p => receiptNumbers.Contains(p.ReceiptNumber))
            .Select(p => new RecordedPayment(p.ReceiptNumber, p.Amount.Amount, p.PaidAt))
            .ToListAsync(cancellationToken);

    public async Task<IReadOnlyCollection<Guid>> KnownPackagesAsync(
        IReadOnlyCollection<Guid> packageIds, CancellationToken cancellationToken = default) =>
        await _dbContext.SessionPackages
            .AsNoTracking()
            .Where(p => packageIds.Contains(p.Id))
            .Select(p => p.Id)
            .ToListAsync(cancellationToken);
}
