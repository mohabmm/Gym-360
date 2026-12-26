using GymApp.Modules.Communication.Application.Queries.IsConversationParticipant;
using GymApp.Modules.Communication.Domain.Repositories;

namespace GymApp.Tests.Application.Communication;

/// <summary>
/// The chat hub asks this before it lets a connection listen to a conversation's live messages
/// (JoinConversation used to accept any conversation id from any signed-in user).
/// </summary>
public class IsConversationParticipantQueryHandlerTests
{
    private static readonly Guid ConversationId = Guid.NewGuid();
    private static readonly Guid Member = Guid.NewGuid();
    private static readonly Guid Coach = Guid.NewGuid();

    private readonly IConversationRepository _conversations = Substitute.For<IConversationRepository>();

    private async Task<bool> IsParticipant(Guid userId)
    {
        var sut = new IsConversationParticipantQueryHandler(_conversations);
        var result = await sut.Handle(new IsConversationParticipantQuery(ConversationId, userId), CancellationToken.None);
        result.IsSuccess.Should().BeTrue();
        return result.Value;
    }

    [Fact]
    public async Task Handle_ParticipantIsLetIn_OutsiderIsNot()
    {
        _conversations.GetParticipantIdsAsync(ConversationId, Arg.Any<CancellationToken>())
            .Returns(new[] { Member, Coach });

        (await IsParticipant(Member)).Should().BeTrue();
        (await IsParticipant(Coach)).Should().BeTrue();
        (await IsParticipant(Guid.NewGuid())).Should().BeFalse();
    }

    [Fact]
    public async Task Handle_UnknownConversation_IsNotJoinable()
    {
        _conversations.GetParticipantIdsAsync(ConversationId, Arg.Any<CancellationToken>())
            .Returns((IReadOnlyList<Guid>?)null);

        (await IsParticipant(Member)).Should().BeFalse();
    }
}
