using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Communication.Application.Abstractions;
using GymApp.Modules.Communication.Domain.Entities;
using GymApp.Modules.Communication.Domain.Enums;
using GymApp.Modules.Communication.Domain.Errors;
using GymApp.Modules.Communication.Domain.Repositories;

namespace GymApp.Modules.Communication.Application.Commands.Broadcast;

internal sealed class BroadcastCommandHandler : ICommandHandler<BroadcastCommand>
{
    private readonly IConversationRepository _conversationRepository;
    private readonly ICommunicationUnitOfWork _unitOfWork;
    private readonly ITrainerAssignmentLookup _assignments;

    public BroadcastCommandHandler(
        IConversationRepository conversationRepository,
        ICommunicationUnitOfWork unitOfWork,
        ITrainerAssignmentLookup assignments)
    {
        _conversationRepository = conversationRepository;
        _unitOfWork = unitOfWork;
        _assignments = assignments;
    }

    public async Task<Result> Handle(BroadcastCommand request, CancellationToken cancellationToken)
    {
        var recipients = await OwnClientsAmongAsync(request, cancellationToken);
        if (recipients.Count == 0)
            return Result.Failure(CommunicationErrors.NoBroadcastRecipients);

        foreach (var recipientId in recipients)
            await DeliverAsync(request, recipientId, cancellationToken);

        await _unitOfWork.SaveChangesAsync(cancellationToken);

        return Result.Success();
    }

    /// <summary>
    /// The broadcast route is open to coaches only, and the recipient ids come from the request
    /// body. A coach may write to their own clients and nobody else, so every id that is not on
    /// the coach's client list (the same list the coach app's "send to all clients" is built
    /// from) is dropped; an id repeated in the body is delivered once.
    /// </summary>
    private async Task<List<Guid>> OwnClientsAmongAsync(BroadcastCommand request, CancellationToken cancellationToken)
    {
        var clients = await _assignments.GetClientsForTrainerAsync(
            request.SenderId, request.GymId, cancellationToken);

        return request.RecipientIds.Distinct().Where(clients.Contains).ToList();
    }

    private async Task DeliverAsync(BroadcastCommand request, Guid recipientId, CancellationToken cancellationToken)
    {
        var conversation = await _conversationRepository.GetByParticipantsAsync(
            request.GymId, request.SenderId, recipientId, cancellationToken);

        if (conversation is null)
        {
            conversation = Conversation.Create(
                request.GymId,
                ConversationType.Broadcast,
                new List<Guid> { request.SenderId, recipientId });

            await _conversationRepository.AddAsync(conversation, cancellationToken);
        }

        // Do not call Update(): Message.Id is ValueGeneratedNever, so Update() would mark the
        // freshly-created Message as Modified (key is non-default) and emit an UPDATE against a
        // non-existent row → DbUpdateConcurrencyException. Change tracking handles the add.
        conversation.SendMessage(request.SenderId, request.Content);
    }
}
