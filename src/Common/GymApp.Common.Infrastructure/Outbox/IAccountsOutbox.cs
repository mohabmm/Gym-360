using Microsoft.EntityFrameworkCore;

namespace GymApp.Common.Infrastructure.Outbox;

/// <summary>
/// The outbox of people's accounts. Accounts are shared by all gyms, so their events are written
/// next to them and not in any gym's outbox; the outbox job reads them from here.
/// </summary>
public interface IAccountsOutbox
{
    /// <summary>A context that maps <see cref="OutboxMessage"/> and <see cref="OutboxMessageConsumer"/>.</summary>
    DbContext Context { get; }
}
