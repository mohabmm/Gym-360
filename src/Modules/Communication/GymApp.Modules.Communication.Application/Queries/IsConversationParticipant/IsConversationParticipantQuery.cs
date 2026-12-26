using GymApp.Common.Application.Messaging;

namespace GymApp.Modules.Communication.Application.Queries.IsConversationParticipant;

/// <summary>
/// Does this user take part in the conversation? Asked by the chat hub before it lets a
/// connection listen to a conversation's live messages. False when the conversation does not exist.
/// </summary>
public sealed record IsConversationParticipantQuery(Guid ConversationId, Guid UserId) : IQuery<bool>;
