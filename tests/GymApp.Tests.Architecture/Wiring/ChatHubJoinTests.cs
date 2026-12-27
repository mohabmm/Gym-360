using FluentAssertions;
using GymApp.Api.Hubs;
using GymApp.Common.Application.Tenancy;
using GymApp.Common.Domain;
using GymApp.Modules.Communication.Application.Queries.IsConversationParticipant;
using MediatR;
using Microsoft.AspNetCore.SignalR;

namespace GymApp.Tests.Architecture.Wiring;

/// <summary>
/// Joining a conversation's live group used to need only its id: any signed-in user who had it
/// received every message sent there.
/// </summary>
public sealed class ChatHubJoinTests : IDisposable
{
    private const string Connection = "connection-1";

    private static readonly Guid Gym = Guid.NewGuid();
    private static readonly Guid Caller = Guid.NewGuid();
    private static readonly Guid Conversation = Guid.NewGuid();

    private readonly ISender _sender = Substitute.For<ISender>();
    private readonly ITenantContextAccessor _tenant = Substitute.For<ITenantContextAccessor>();
    private readonly IGroupManager _groups = Substitute.For<IGroupManager>();
    private readonly ChatHub _hub;

    public ChatHubJoinTests()
    {
        var context = Substitute.For<HubCallerContext>();
        context.ConnectionId.Returns(Connection);
        context.User.Returns(Callers.SignedIn(Caller, ("gymId", Gym.ToString()), ("schemaPrefix", "g7_")));
        _hub = new ChatHub(_sender, _tenant) { Context = context, Groups = _groups };
    }

    private void ParticipantCheckAnswers(Result<bool> answer) =>
        _sender.Send(new IsConversationParticipantQuery(Conversation, Caller), Arg.Any<CancellationToken>())
            .Returns(answer);

    private async Task JoiningShouldBeRefused()
    {
        var join = () => _hub.JoinConversation(Conversation);

        await join.Should().ThrowAsync<HubException>();
        await _groups.DidNotReceiveWithAnyArgs().AddToGroupAsync(default!, default!, default);
    }

    [Fact]
    public async Task Someone_outside_the_conversation_cannot_listen_to_it()
    {
        ParticipantCheckAnswers(Result.Success(false));

        await JoiningShouldBeRefused();
    }

    [Fact]
    public async Task Nobody_joins_when_the_participant_check_fails()
    {
        ParticipantCheckAnswers(Result.Failure<bool>(new Error("Test.Failed", "The lookup failed.")));

        await JoiningShouldBeRefused();
    }

    // Hub calls skip the tenant middleware: the check must look in the gym of the caller's token.
    [Fact]
    public async Task A_participant_joins_after_a_check_in_their_own_gym()
    {
        ParticipantCheckAnswers(Result.Success(true));

        await _hub.JoinConversation(Conversation);

        _tenant.Received(1).Set(Gym, "g7_", false);
        await _groups.Received(1).AddToGroupAsync(
            Connection, ChatHub.ConversationGroup(Conversation), Arg.Any<CancellationToken>());
    }

    public void Dispose() => _hub.Dispose();
}
