using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Communication.Domain.Repositories;

namespace GymApp.Modules.Communication.Application.Queries.IsConversationParticipant;

internal sealed class IsConversationParticipantQueryHandler : IQueryHandler<IsConversationParticipantQuery, bool>
{
    private readonly IConversationRepository _conversations;

    public IsConversationParticipantQueryHandler(IConversationRepository conversations) =>
        _conversations = conversations;

    public async Task<Result<bool>> Handle(IsConversationParticipantQuery request, CancellationToken cancellationToken)
    {
        var participants = await _conversations.GetParticipantIdsAsync(request.ConversationId, cancellationToken);

        return Result.Success(participants is not null && participants.Contains(request.UserId));
    }
}
