using System.Security.Claims;
using GymApp.Api.Hubs;
using GymApp.Common.Application.Abstractions;
using GymApp.Common.Application.Tenancy;
using GymApp.Modules.Communication.Domain.Entities;
using GymApp.Modules.Communication.Domain.Enums;
using GymApp.Modules.Communication.Infrastructure.Data;
using Microsoft.AspNetCore.Http.Features;
using Microsoft.AspNetCore.SignalR;
using Microsoft.Extensions.DependencyInjection;
using NSubstitute;

namespace GymApp.Tests.Integration.HardTenancy;

/// <summary>Live chat: who may listen to a conversation. The hub finds the gym by itself, from the caller's token.</summary>
public sealed class ChatListeningTests : HardTenancyTest
{
    private readonly Guid _coach = Guid.NewGuid();
    private readonly Guid _member = Guid.NewGuid();

    public ChatListeningTests(HardTenancyWebAppFactory factory) : base(factory) { }

    private async Task<Guid> ConversationInAsync(GymRegistration gym)
    {
        using var scope = Factory.ScopeFor(gym);
        var communication = scope.ServiceProvider.GetRequiredService<CommunicationDbContext>();
        var conversation = Conversation.Create(gym.GymId, ConversationType.Direct, new List<Guid> { _coach, _member });
        communication.Add(conversation);
        await communication.SaveChangesAsync();
        return conversation.Id;
    }

    private async Task<List<string>> ListenAsync(Guid conversation, params Claim[] token)
    {
        using var scope = Factory.Services.CreateScope();
        var groups = Substitute.For<IGroupManager>();
        using var hub = ActivatorUtilities.CreateInstance<ChatHub>(scope.ServiceProvider);
        hub.Context = new Connection(new ClaimsPrincipal(new ClaimsIdentity(token, "test")));
        hub.Groups = groups;
        await hub.OnConnectedAsync();
        await hub.JoinConversation(conversation);
        return groups.ReceivedCalls()
            .Where(call => call.GetMethodInfo().Name == nameof(IGroupManager.AddToGroupAsync))
            .Select(call => (string)call.GetArguments()[1]!)
            .ToList();
    }

    private static Claim[] TokenOf(Guid user, GymRegistration gym) => new[]
    {
        new Claim("sub", user.ToString()), new Claim("gymId", gym.GymId.ToString()), new Claim("schemaPrefix", gym.SchemaPrefix),
    };

    [Fact]
    public async Task The_two_people_in_a_conversation_hear_it_live()
    {
        var gym = await OpenGymAsync();
        var conversation = await ConversationInAsync(gym);

        foreach (var person in new[] { _coach, _member })
            (await ListenAsync(conversation, TokenOf(person, gym))).Should().Equal(
                ChatHub.UserGroup(person), ChatHub.ConversationGroup(conversation));
    }

    [Fact]
    public async Task Nobody_else_can_listen_in()
    {
        var (gym, otherGym) = (await OpenGymAsync(), await OpenGymAsync());
        var conversation = await ConversationInAsync(gym);

        await RefusedAsync(TokenOf(Guid.NewGuid(), gym));
        await RefusedAsync(TokenOf(_member, otherGym));
        await RefusedAsync(new Claim("sub", _member.ToString()));
        await RefusedAsync();

        async Task RefusedAsync(params Claim[] token) =>
            await FluentActions.Awaiting(() => ListenAsync(conversation, token)).Should().ThrowAsync<HubException>();
    }

    private enum Person { Coach, MemberInTheChat, MemberElsewhereInTheApp, Stranger }

    /// <summary>Four open apps, and which of them hear what the server says.</summary>
    private async Task<(IChatNotifier Server, Func<List<(Person, string)>> Heard)> FourAppsAsync(Guid conversation, GymRegistration gym)
    {
        var apps = new Dictionary<Person, List<string>>
        {
            [Person.Coach] = await ListenAsync(conversation, TokenOf(_coach, gym)),
            [Person.MemberInTheChat] = await ListenAsync(conversation, TokenOf(_member, gym)),
            [Person.MemberElsewhereInTheApp] = [ChatHub.UserGroup(_member)],
            [Person.Stranger] = [ChatHub.UserGroup(Guid.NewGuid())],
        };
        var hub = Substitute.For<IHubContext<ChatHub>>();
        using var scope = Factory.Services.CreateScope();
        var server = (IChatNotifier)ActivatorUtilities.CreateInstance(
            scope.ServiceProvider, scope.ServiceProvider.GetRequiredService<IChatNotifier>().GetType(), hub);
        return (server, () =>
        {
            var heard = SaidBy(hub).SelectMany(said => apps.Where(app => app.Value.Contains(said.Group)).Select(app => (app.Key, said.What))).Distinct().ToList();
            hub.Clients.ClearReceivedCalls();
            return heard;
        });
    }

    /// <summary>What the server said since the last look, and to which group; it may never speak to everybody at once.</summary>
    private static List<(string Group, string What)> SaidBy(IHubContext<ChatHub> hub)
    {
        var spoken = hub.Clients.ReceivedCalls().ToList();
        spoken.Should().OnlyContain(call => call.GetMethodInfo().Name == nameof(IHubClients.Group), "a chat is told to its own people only");
        var groups = spoken.Select(call => (string)call.GetArguments()[0]!).Distinct().ToList();
        return groups.SelectMany(group => EventsSentTo(hub.Clients.Group(group)).Select(what => (group, what))).ToList();
    }

    private static List<string> EventsSentTo(IClientProxy group)
    {
        var events = group.ReceivedCalls().Select(call => (string)call.GetArguments()[0]!).ToList();
        group.ClearReceivedCalls();
        return events;
    }

    [Fact]
    public async Task What_happens_in_a_chat_is_heard_by_its_two_people_at_once_and_by_nobody_else()
    {
        var gym = await OpenGymAsync();
        var conversation = await ConversationInAsync(gym);
        var (server, heard) = await FourAppsAsync(conversation, gym);

        await server.NotifyMessageReceivedAsync(new ChatMessageNotification
        {
            ConversationId = conversation, MessageId = Guid.NewGuid(), SenderId = _coach, RecipientId = _member,
            Content = "See you at 7", MediaType = "None", SentAt = DateTime.UtcNow,
        });
        heard().Should().BeEquivalentTo(new[]
        {
            (Person.Coach, ChatHub.MessageReceivedEvent), (Person.MemberInTheChat, ChatHub.MessageReceivedEvent),
            (Person.MemberElsewhereInTheApp, ChatHub.MessageReceivedEvent),
        });

        await server.NotifyMessagesReadAsync(conversation, _member, DateTime.UtcNow);
        heard().Should().Contain((Person.Coach, ChatHub.MessagesReadEvent), "the two ticks turn blue").And.NotContain(h => h.Item1 == Person.Stranger);

        await server.NotifyConversationCreatedAsync(new ConversationCreatedNotification
        {
            ConversationId = conversation, InitiatorId = _coach, OtherParticipantId = _member, GymId = gym.GymId,
        });
        heard().Select(h => h.Item1).Should().BeEquivalentTo(new[] { Person.Coach, Person.MemberInTheChat, Person.MemberElsewhereInTheApp });
    }

    private sealed class Connection(ClaimsPrincipal user) : HubCallerContext
    {
        public override string ConnectionId => "connection";
        public override string? UserIdentifier => null;
        public override ClaimsPrincipal User => user;
        public override IDictionary<object, object?> Items { get; } = new Dictionary<object, object?>();
        public override IFeatureCollection Features { get; } = new FeatureCollection();
        public override CancellationToken ConnectionAborted => CancellationToken.None;
        public override void Abort() { }
    }
}
