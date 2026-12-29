using System.Text.Json;
using GymApp.Modules.Billing.Application.Abstractions;
using GymApp.Modules.Billing.Application.Services;
using GymApp.Modules.Billing.Domain.ValueObjects;
using GymApp.Modules.Billing.Infrastructure.Data;
using GymApp.Modules.Billing.Infrastructure.Persistence.ReadModels;
using GymApp.Modules.Scheduling.IntegrationEvents;
using Microsoft.EntityFrameworkCore;

namespace GymApp.Modules.Billing.Infrastructure.Services;

internal sealed class SessionReviewLookup : ISessionReviewLookup
{
    private readonly BillingDbContext _dbContext;

    public SessionReviewLookup(BillingDbContext dbContext) => _dbContext = dbContext;

    public async Task<bool> AnyWaitingAsync(IReadOnlyCollection<Guid> sessionIds, CancellationToken cancellationToken = default) =>
        sessionIds.Count > 0
        && await _dbContext.SessionConfirmations
            .AsNoTracking()
            .AnyAsync(s => sessionIds.Contains(s.Id) && s.MemberConfirmation == SessionConfirmationReadModel.Disputed, cancellationToken);

    public async Task<IReadOnlyList<Guid>> JustRecordedAsync(PackageParticipants pair, CancellationToken cancellationToken = default)
    {
        var (member, trainer) = (pair.MemberId.ToString(), pair.TrainerId.ToString());
        // One that could not be delivered for longer than that must not keep the desk from cancelling.
        var since = DateTime.UtcNow - PackageThatCounts.OnItsWay;
        var onTheirWay = await _dbContext.OutboxMessages
            .AsNoTracking()
            .Where(m => m.ProcessedOnUtc == null && m.OccurredOnUtc >= since && m.Type == nameof(SessionCompletedIntegrationEvent))
            .Where(m => m.Content.Contains(member) && m.Content.Contains(trainer))
            .Select(m => m.Content)
            .ToListAsync(cancellationToken);
        return onTheirWay.Select(SessionIdOf).ToList();
    }

    private static Guid SessionIdOf(string recorded)
    {
        using var json = JsonDocument.Parse(recorded);
        return json.RootElement.GetProperty(nameof(SessionCompletedIntegrationEvent.SessionId)).GetGuid();
    }
}
