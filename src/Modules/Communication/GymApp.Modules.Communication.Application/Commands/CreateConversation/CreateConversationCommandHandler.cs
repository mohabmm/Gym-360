using GymApp.Common.Application.Abstractions;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Communication.Application.Abstractions;
using GymApp.Modules.Communication.Domain.Entities;
using GymApp.Modules.Communication.Domain.Enums;
using GymApp.Modules.Communication.Domain.Errors;
using GymApp.Modules.Communication.Domain.Repositories;
using GymApp.Modules.Identity.Shared;

namespace GymApp.Modules.Communication.Application.Commands.CreateConversation;

internal sealed class CreateConversationCommandHandler : ICommandHandler<CreateConversationCommand, Guid>
{
    private const string MemberRole = "trainee";

    private readonly IConversationRepository _conversationRepository;
    private readonly ICommunicationUnitOfWork _unitOfWork;
    private readonly IChatNotifier _chatNotifier;
    private readonly IUserProfileLookup _users;

    public CreateConversationCommandHandler(
        IConversationRepository conversationRepository,
        ICommunicationUnitOfWork unitOfWork,
        IChatNotifier chatNotifier,
        IUserProfileLookup users)
    {
        _conversationRepository = conversationRepository;
        _unitOfWork = unitOfWork;
        _chatNotifier = chatNotifier;
        _users = users;
    }

    public async Task<Result<Guid>> Handle(CreateConversationCommand request, CancellationToken cancellationToken)
    {
        if (await AreBothMembersAsync(request, cancellationToken))
            return Result.Failure<Guid>(CommunicationErrors.MemberToMemberChat);

        // Idempotent: if a direct conversation between these two participants already exists in
        // this gym, return its id. The previous behavior was to fail with ConversationAlreadyExists,
        // which forced clients to handle the error and re-fetch — wasteful round-trip and a flaky
        // race when two clients open the chat simultaneously.
        var existing = await _conversationRepository.GetByParticipantsAsync(
            request.GymId, request.Participant1, request.Participant2, cancellationToken);

        if (existing is not null)
            return Result.Success(existing.Id);

        var conversation = Conversation.Create(
            request.GymId,
            ConversationType.Direct,
            new List<Guid> { request.Participant1, request.Participant2 });

        await _conversationRepository.AddAsync(conversation, cancellationToken);
        await _unitOfWork.SaveChangesAsync(cancellationToken);

        await _chatNotifier.NotifyConversationCreatedAsync(
            new ConversationCreatedNotification
            {
                ConversationId = conversation.Id,
                InitiatorId = request.Participant1,
                OtherParticipantId = request.Participant2,
                GymId = request.GymId
            },
            cancellationToken);

        return Result.Success(conversation.Id);
    }

    // FOUNDER_DECISIONS Q20: members are private to each other, so there is no member-to-member chat.
    private async Task<bool> AreBothMembersAsync(CreateConversationCommand request, CancellationToken cancellationToken)
    {
        var profiles = await _users.GetProfilesAsync(new[] { request.Participant1, request.Participant2 }, cancellationToken);
        return profiles.Count == 2 && profiles.Values.All(p => p.Role == MemberRole);
    }
}
