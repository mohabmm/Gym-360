using GymApp.Common.Application.Tenancy;
using GymApp.Common.Domain;
using GymApp.Common.Infrastructure.Tenancy;
using MediatR;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;
using Newtonsoft.Json;
using Quartz;

namespace GymApp.Common.Infrastructure.Outbox;

[DisallowConcurrentExecution]
public sealed class ProcessOutboxMessagesJob : IJob
{
    private static readonly JsonSerializerSettings JsonSettings = new()
    {
        TypeNameHandling = TypeNameHandling.All
    };

    private readonly IServiceScopeFactory _scopeFactory;
    private readonly TenancyOptions _tenancyOptions;
    private readonly OutboxOptions _options;
    private readonly ILogger<ProcessOutboxMessagesJob> _logger;

    public ProcessOutboxMessagesJob(
        IServiceScopeFactory scopeFactory,
        IOptions<TenancyOptions> tenancyOptions,
        IOptions<OutboxOptions> options,
        ILogger<ProcessOutboxMessagesJob> logger)
    {
        _scopeFactory = scopeFactory;
        _tenancyOptions = tenancyOptions.Value;
        _options = options.Value;
        _logger = logger;
    }

    public async Task Execute(IJobExecutionContext context)
    {
        await TryDrainAsync(Accounts, context.CancellationToken);

        if (_tenancyOptions.Mode != TenancyMode.Hard)
        {
            await TryDrainAsync(new Source("soft", Gym: null, GymsOutbox), context.CancellationToken);
            return;
        }

        foreach (var gym in await ActiveGymsAsync(context.CancellationToken))
            await TryDrainAsync(new Source(gym.SchemaPrefix, gym, GymsOutbox), context.CancellationToken);
    }

    /// <summary>One outbox: a gym's own, the shared one (Soft mode), or the one of the accounts.</summary>
    private sealed record Source(string Label, GymRegistration? Gym, Func<IServiceProvider, DbContext> Open);

    // People's accounts belong to no gym: what happens to them waits in a table of their own.
    private static readonly Source Accounts =
        new("accounts", Gym: null, services => services.GetRequiredService<IAccountsOutbox>().Context);

    private static DbContext GymsOutbox(IServiceProvider services) => services.GetRequiredService<OutboxDbContext>();

    private async Task<IReadOnlyList<GymRegistration>> ActiveGymsAsync(CancellationToken cancellationToken)
    {
        using var scope = _scopeFactory.CreateScope();
        return await scope.ServiceProvider.GetRequiredService<IGymRegistry>().GetActiveAsync(cancellationToken);
    }

    /// <summary>One outbox that can't be read or saved never holds up the ones after it.</summary>
    private async Task TryDrainAsync(Source source, CancellationToken cancellationToken)
    {
        try
        {
            await DrainAsync(source, cancellationToken);
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            _logger.LogError(ex, "Outbox {Source} could not be processed; it is tried again next run", source.Label);
        }
    }

    private IServiceScope CreateScopeFor(GymRegistration? gym)
    {
        var scope = _scopeFactory.CreateScope();
        if (gym is not null)
            scope.ServiceProvider.GetRequiredService<ITenantContextAccessor>()
                .Set(gym.GymId, gym.SchemaPrefix, isOwnerScope: false);
        return scope;
    }

    private async Task DrainAsync(Source source, CancellationToken cancellationToken)
    {
        using var scope = CreateScopeFor(source.Gym);
        var dbContext = source.Open(scope.ServiceProvider);

        var messages = await dbContext.Set<OutboxMessage>()
            .Where(m => m.ProcessedOnUtc == null)
            .OrderBy(m => m.OccurredOnUtc)
            .Take(_options.BatchSize)
            .ToListAsync(cancellationToken);

        if (messages.Count == 0) return;

        // Pre-load which (message, handler) pairs already ran, so a retried message only
        // re-invokes the handler(s) that previously failed.
        var messageIds = messages.Select(m => m.Id).ToList();
        var consumed = (await dbContext.Set<OutboxMessageConsumer>()
                .Where(c => messageIds.Contains(c.OutboxMessageId))
                .ToListAsync(cancellationToken))
            .GroupBy(c => c.OutboxMessageId)
            .ToDictionary(g => g.Key, g => g.Select(c => c.Name).ToHashSet());

        var batch = new Batch(scope.ServiceProvider, dbContext, source, cancellationToken);
        foreach (var message in messages)
        {
            var consumedNames = consumed.GetValueOrDefault(message.Id) ?? new HashSet<string>();
            await ProcessMessageAsync(batch, message, consumedNames);
        }

        await dbContext.SaveChangesAsync(cancellationToken);
    }

    private sealed record Batch(
        IServiceProvider Services,
        DbContext DbContext,
        Source Source,
        CancellationToken CancellationToken);

    private async Task ProcessMessageAsync(Batch batch, OutboxMessage message, HashSet<string> consumedNames)
    {
        var integrationEvent = TryDeserialize(message);
        if (integrationEvent is null)
            return;

        var lastError = await RunHandlersAsync(batch, message, integrationEvent, consumedNames);
        ApplyOutcome(message, lastError);
    }

    /// <summary>
    /// Returns the deserialized event, or null after dead-lettering a message whose
    /// content can never be processed.
    /// </summary>
    private object? TryDeserialize(OutboxMessage message)
    {
        object? integrationEvent;
        try
        {
            integrationEvent = JsonConvert.DeserializeObject(message.Content, JsonSettings);
        }
        catch (Exception ex)
        {
            // Undeserializable content never succeeds — dead-letter immediately.
            _logger.LogError(ex, "Unable to deserialize outbox message {MessageId}", message.Id);
            message.Error = ex.ToString();
            message.ProcessedOnUtc = DateTime.UtcNow;
            return null;
        }

        if (integrationEvent is null)
        {
            _logger.LogWarning("Null payload for outbox message {MessageId}", message.Id);
            message.Error = "Deserialized payload was null.";
            message.ProcessedOnUtc = DateTime.UtcNow;
        }

        return integrationEvent;
    }

    /// <summary>
    /// Invokes every not-yet-consumed handler for the event. Returns the last handler
    /// failure, or null when all handlers succeeded.
    /// </summary>
    private async Task<Exception?> RunHandlersAsync(
        Batch batch, OutboxMessage message, object integrationEvent, HashSet<string> consumedNames)
    {
        var handlerTypes = batch.Services.GetServices(HandlerInterfaceOf(integrationEvent))
            .Select(h => h!.GetType())
            .ToList();

        Exception? lastError = null;

        foreach (var handlerType in handlerTypes)
        {
            // Namespace-qualified: several modules declare handlers with the same short
            // type name for one event, and each of them must run.
            var handlerName = OutboxConsumerName.For(handlerType);

            if (OutboxConsumerName.IsConsumed(handlerType, consumedNames, handlerTypes))
                continue; // already ran on a previous attempt

            try
            {
                await InvokeInOwnScopeAsync(batch, handlerType, integrationEvent);

                // Record consumption immediately so a crash/failure after this handler does not
                // re-run it on the next tick (shrinks the at-least-once double-fire window).
                batch.DbContext.Set<OutboxMessageConsumer>().Add(new OutboxMessageConsumer
                {
                    OutboxMessageId = message.Id,
                    Name = handlerName
                });
                await batch.DbContext.SaveChangesAsync(batch.CancellationToken);
                consumedNames.Add(handlerName);
            }
            catch (Exception ex)
            {
                // Keep going so independent handlers still run; this handler retries next tick.
                lastError = ex;
                _logger.LogError(ex,
                    "Handler {Handler} failed for outbox message {MessageId} (type {Type}, outbox {Source})",
                    handlerName, message.Id, message.Type, batch.Source.Label);
            }
        }

        return lastError;
    }

    private static Type HandlerInterfaceOf(object integrationEvent) =>
        typeof(INotificationHandler<>).MakeGenericType(integrationEvent.GetType());

    /// <summary>
    /// Every handler gets its own scope, so its own DbContexts. In a shared one, a record the
    /// database refused stayed tracked and was saved again with whatever came next: every later
    /// session and payment of the gym failed with it until all of them were given up.
    /// </summary>
    private async Task InvokeInOwnScopeAsync(Batch batch, Type handlerType, object integrationEvent)
    {
        using var scope = CreateScopeFor(batch.Source.Gym ?? await GymNamedInAsync(integrationEvent, batch));
        var contract = HandlerInterfaceOf(integrationEvent);
        var handler = scope.ServiceProvider.GetServices(contract).First(h => h!.GetType() == handlerType);
        await (Task)contract.GetMethod("Handle")!.Invoke(handler, new[] { integrationEvent, batch.CancellationToken })!;
    }

    /// <summary>What happened to an account is handled in the tables of the gym it happened at.</summary>
    private async Task<GymRegistration?> GymNamedInAsync(object integrationEvent, Batch batch) =>
        _tenancyOptions.Mode == TenancyMode.Hard && integrationEvent is IGymIntegrationEvent atGym
            ? await batch.Services.GetRequiredService<IGymRegistry>().FindAsync(atGym.GymId, batch.CancellationToken)
            : null;

    private void ApplyOutcome(OutboxMessage message, Exception? lastError)
    {
        if (lastError is null)
        {
            message.ProcessedOnUtc = DateTime.UtcNow;
            return;
        }

        message.RetryCount++;
        message.Error = lastError.ToString();
        if (message.RetryCount >= _options.MaxRetryCount)
        {
            // Dead-letter: stop retrying so a poison message cannot wedge the queue.
            message.ProcessedOnUtc = DateTime.UtcNow;
            _logger.LogError(
                "Outbox message {MessageId} (type {Type}) dead-lettered after {Attempts} attempts",
                message.Id, message.Type, message.RetryCount);
        }
    }
}
