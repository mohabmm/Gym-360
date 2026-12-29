using GymApp.Common.Application.Time;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Infrastructure.Data;
using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Gyms.Shared;
using Microsoft.EntityFrameworkCore;

namespace GymApp.Modules.Billing.Infrastructure.Services;

internal sealed class TimeWithGymLookup : ITimeWithGymLookup
{
    private readonly BillingDbContext _dbContext;
    private readonly IGymMemberJoinDateLookup _joined;

    public TimeWithGymLookup(BillingDbContext dbContext, IGymMemberJoinDateLookup joined)
    {
        _dbContext = dbContext;
        _joined = joined;
    }

    public async Task<TimeWithGym> GetAsync(Guid gymId, Guid memberId, CancellationToken cancellationToken = default)
    {
        var taken = await SessionsTakenAsync(gymId, memberId, cancellationToken);
        var joinedAt = await _joined.GetJoinedAtAsync(gymId, memberId, cancellationToken);
        var first = taken.Append(joinedAt).Min();
        return new TimeWithGym(first is { } day ? GymCalendar.LocalDate(day) : null, taken.Count);
    }

    /// <summary>When each session of the member's packages was counted; a session taken back is not one.</summary>
    private async Task<IReadOnlyList<DateTime?>> SessionsTakenAsync(Guid gymId, Guid memberId, CancellationToken cancellationToken)
    {
        var usages = await _dbContext.PackageUsages
            .AsNoTracking()
            .Where(u => _dbContext.SessionPackages.Any(p => p.Id == u.SessionPackageId && p.GymId == gymId && p.MemberId == memberId))
            .Where(u => u.UsageType == PackageUsageType.Completed || u.UsageType == PackageUsageType.Reversed)
            .Select(u => new { u.SessionId, u.UsageType, u.UsedAt })
            .ToListAsync(cancellationToken);

        return usages
            .GroupBy(u => u.SessionId)
            .Where(g => g.All(u => u.UsageType != PackageUsageType.Reversed))
            .Select(g => (DateTime?)g.Min(u => u.UsedAt))
            .ToList();
    }
}
