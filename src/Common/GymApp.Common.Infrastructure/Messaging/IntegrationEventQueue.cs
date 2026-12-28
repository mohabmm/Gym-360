using GymApp.Common.Domain;

namespace GymApp.Common.Infrastructure.Messaging;

/// <summary>An event and the id its outbox row is saved under.</summary>
public sealed record QueuedEvent(Guid MessageId, IIntegrationEvent Event);

/// <summary>
/// Scoped, per-request holder for integration events awaiting durable dispatch. Populated by
/// <see cref="IntegrationEventPublisher"/> during a command and drained by
/// <c>ConvertDomainEventsToOutboxMessagesInterceptor</c> on SaveChanges, so the events land in
/// the outbox within the same transaction as the command's state change.
/// </summary>
public sealed class IntegrationEventQueue
{
    private readonly List<QueuedEvent> _events = new();

    public void Add(IIntegrationEvent integrationEvent, Guid? messageId = null) =>
        _events.Add(new QueuedEvent(messageId ?? Guid.NewGuid(), integrationEvent));

    public bool HasEvents => _events.Count > 0;

    /// <summary>Returns the queued events and clears the queue (so a second SaveChanges in the
    /// same scope does not re-emit them).</summary>
    public IReadOnlyList<QueuedEvent> Drain()
    {
        var drained = _events.ToList();
        _events.Clear();
        return drained;
    }
}
