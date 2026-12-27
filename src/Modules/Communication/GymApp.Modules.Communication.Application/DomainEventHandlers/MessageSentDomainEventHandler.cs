using GymApp.Common.Application.FeatureFlags;
using GymApp.Modules.Communication.Application.Notifications;
using GymApp.Modules.Communication.Domain.Enums;
using GymApp.Modules.Communication.Domain.Events;
using MediatR;

namespace GymApp.Modules.Communication.Application.DomainEventHandlers;

/// <summary>
/// Rings the phone of the person a chat message (or a coach's broadcast) was written to. The live
/// chat connection only reaches an app that is open.
/// </summary>
internal sealed class MessageSentDomainEventHandler : INotificationHandler<MessageSentDomainEvent>
{
    private readonly IFeatureFlagService _featureFlags;
    private readonly PtNotifier _notifier;

    public MessageSentDomainEventHandler(IFeatureFlagService featureFlags, PtNotifier notifier)
    {
        _featureFlags = featureFlags;
        _notifier = notifier;
    }

    public async Task Handle(MessageSentDomainEvent message, CancellationToken cancellationToken)
    {
        if (!await _featureFlags.IsEnabledAsync(message.GymId, FeatureKeys.CommunicationChat, cancellationToken))
            return;

        var senderName = await _notifier.DisplayNameAsync(message.SenderId, cancellationToken);
        var data = new Dictionary<string, string>
        {
            ["type"] = "chat_message",
            ["conversationId"] = message.ConversationId.ToString(),
            ["gymId"] = message.GymId.ToString(),
            // Both apps keep their chats here.
            ["route"] = "/more/chat",
        };

        await _notifier.SendAsync(
            new PtNotification(message.GymId, new[] { message.ReceiverId }, NotificationType.Message,
                NotificationTexts.ChatMessage(senderName), data)
            {
                Delivery = NotificationDelivery.PhoneOnly,
            },
            cancellationToken);
    }
}
