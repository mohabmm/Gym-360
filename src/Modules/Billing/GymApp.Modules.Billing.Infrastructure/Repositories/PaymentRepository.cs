using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Billing.Domain.ValueObjects;
using GymApp.Modules.Billing.Infrastructure.Data;
using Microsoft.EntityFrameworkCore;

namespace GymApp.Modules.Billing.Infrastructure.Repositories;

internal sealed class PaymentRepository : IPaymentRepository
{
    private readonly BillingDbContext _dbContext;

    public PaymentRepository(BillingDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<Payment?> GetByIdAsync(Guid id, CancellationToken cancellationToken = default)
    {
        return await _dbContext.Payments
            .FirstOrDefaultAsync(p => p.Id == id, cancellationToken);
    }

    public async Task<IReadOnlyList<Payment>> GetByGymIdAsync(
        Guid gymId,
        DateTime from,
        DateTime to,
        int page,
        int pageSize,
        CancellationToken cancellationToken = default)
    {
        return await PaidBetween(gymId, from, to)
            .OrderByDescending(p => p.PaidAt ?? p.CreatedAt)
            .Skip((page - 1) * pageSize)
            .Take(pageSize)
            .ToListAsync(cancellationToken);
    }

    public Task<int> CountByGymIdAsync(Guid gymId, DateTime from, DateTime to, CancellationToken cancellationToken = default) =>
        PaidBetween(gymId, from, to).CountAsync(cancellationToken);

    private IQueryable<Payment> PaidBetween(Guid gymId, DateTime from, DateTime to) =>
        _dbContext.Payments
            .AsNoTracking()
            .Where(p => p.GymId == gymId && (p.PaidAt ?? p.CreatedAt) >= from && (p.PaidAt ?? p.CreatedAt) <= to);

    public async Task<IReadOnlyList<Payment>> GetByMemberAsync(
        Guid gymId,
        Guid memberId,
        CancellationToken cancellationToken = default)
    {
        return await _dbContext.Payments
            .AsNoTracking()
            .Where(p => p.GymId == gymId && p.MemberId == memberId)
            .OrderByDescending(p => p.PaidAt ?? p.CreatedAt)
            .ToListAsync(cancellationToken);
    }

    public async Task<IReadOnlyList<Payment>> GetForPackagesAsync(
        IReadOnlyCollection<Guid> packageIds, CancellationToken cancellationToken = default) =>
        await _dbContext.Payments
            .AsNoTracking()
            .Where(p => p.Purpose == PaymentPurpose.SessionPackage)
            .Where(p => p.ReferenceId != null && packageIds.Contains(p.ReferenceId.Value))
            .ToListAsync(cancellationToken);

    public async Task<MoneyMoved> GetPackageMoneyAsync(
        Guid gymId, MoneyPeriod period, CancellationToken cancellationToken = default)
    {
        var amounts = await _dbContext.Payments
            .AsNoTracking()
            .Where(p => p.GymId == gymId && p.Purpose == PaymentPurpose.SessionPackage && p.Status == PaymentStatus.Completed)
            .Where(p => (p.PaidAt ?? p.CreatedAt) >= period.FromUtc && (p.PaidAt ?? p.CreatedAt) < period.ToUtc)
            .Select(p => p.Amount.Amount)
            .ToListAsync(cancellationToken);
        return new MoneyMoved(amounts.Where(a => a > 0m).Sum(), -amounts.Where(a => a < 0m).Sum());
    }

    public async Task AddAsync(Payment payment, CancellationToken cancellationToken = default)
    {
        await _dbContext.Payments.AddAsync(payment, cancellationToken);
    }

    public void Update(Payment payment)
    {
        _dbContext.Payments.Update(payment);
    }

    public async Task<decimal> GetRevenueAsync(
        Guid gymId,
        DateTime from,
        DateTime to,
        CancellationToken cancellationToken = default)
    {
        return await _dbContext.Payments
            .AsNoTracking()
            .Where(p => p.GymId == gymId
                && p.Status == PaymentStatus.Completed
                && p.PaidAt >= from
                && p.PaidAt <= to)
            .SumAsync(p => p.Amount.Amount, cancellationToken);
    }
}
