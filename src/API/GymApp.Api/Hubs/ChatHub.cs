using System.Security.Claims;
using GymApp.Common.Application.Tenancy;
using GymApp.Modules.Communication.Application.Queries.IsConversationParticipant;
using MediatR;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.SignalR;

namespace GymApp.Api.Hubs;

/// <summary>
/// SignalR hub for real-time conversation messaging. Clients join one group per
/// conversation they have open and receive <c>message_received</c> / <c>messages_read</c>
/// events when other participants send or read messages. Server-authoritative — clients
/// cannot push to other clients directly; they must POST through the REST API which
/// in turn invokes <c>IChatNotifier</c> to fan out via this hub.
/// </summary>
[Authorize]
public sealed class ChatHub : Hub
{
    public const string HubPath = "/hubs/chat";
    public const string MessageReceivedEvent = "message_received";
    public const string MessagesReadEvent = "messages_read";
    public const string ConversationCreatedEvent = "conversation_created";

    public static string ConversationGroup(Guid conversationId) => $"conv:{conversationId}";
    public static string UserGroup(Guid userId) => $"user:{userId}";

    private readonly ISender _sender;
    private readonly ITenantContextAccessor _tenant;

    public ChatHub(ISender sender, ITenantContextAccessor tenant)
    {
        _sender = sender;
        _tenant = tenant;
    }

    public override async Task OnConnectedAsync()
    {
        // Auto-join the per-user group so server can push events targeted at this user
        // (e.g. unread-count bump on a conversation they don't currently have open).
        if (TryGetCallerId(out var userId))
            await Groups.AddToGroupAsync(Context.ConnectionId, UserGroup(userId));

        await base.OnConnectedAsync();
    }

    /// <summary>
    /// Subscribe a client connection to a conversation group for real-time messages. Only a
    /// participant may listen: without the check any signed-in user who knew (or guessed) a
    /// conversation id received every message sent in it.
    /// </summary>
    public async Task JoinConversation(Guid conversationId)
    {
        if (!await IsCallerParticipantAsync(conversationId))
            throw new HubException("You are not a participant in this conversation.");

        await Groups.AddToGroupAsync(Context.ConnectionId, ConversationGroup(conversationId));
    }

    public Task LeaveConversation(Guid conversationId) =>
        Groups.RemoveFromGroupAsync(Context.ConnectionId, ConversationGroup(conversationId));

    private bool TryGetCallerId(out Guid userId) =>
        Guid.TryParse(
            Context.User?.FindFirstValue("sub") ?? Context.User?.FindFirstValue(ClaimTypes.NameIdentifier),
            out userId);

    /// <summary>
    /// Fails closed: an unknown caller, an unknown conversation or a lookup that throws all mean
    /// "do not join". The apps keep working without the live group (they still get the per-user
    /// signal and the REST history), so refusing is the safe side.
    /// </summary>
    private async Task<bool> IsCallerParticipantAsync(Guid conversationId)
    {
        if (!TryGetCallerId(out var userId))
            return false;

        UseCallerGymSchema();

        try
        {
            var result = await _sender.Send(
                new IsConversationParticipantQuery(conversationId, userId), Context.ConnectionAborted);
            return result.IsSuccess && result.Value;
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            return false;
        }
    }

    /// <summary>
    /// Hub calls do not pass through TenantResolutionMiddleware (it runs once, for the request
    /// that opened the connection), so this call's scope has no gym yet. Conversations live in
    /// the per-gym schema: point the scope at the gym in the caller's token, the same two claims
    /// the middleware reads for REST chat calls.
    /// </summary>
    private void UseCallerGymSchema()
    {
        if (Guid.TryParse(Context.User?.FindFirstValue("gymId"), out var gymId))
            _tenant.Set(gymId, Context.User?.FindFirstValue("schemaPrefix") ?? string.Empty, isOwnerScope: false);
    }
}
