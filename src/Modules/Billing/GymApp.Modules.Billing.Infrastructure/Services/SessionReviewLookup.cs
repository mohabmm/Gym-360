using GymApp.Modules.Billing.Application.Abstractions;
using GymApp.Modules.Billing.Infrastructure.Data;
using GymApp.Modules.Billing.Infrastructure.Persistence.ReadModels;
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
}
