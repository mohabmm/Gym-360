using System.Security.Claims;
using GymApp.Api.Hubs;
using GymApp.Common.Application.Tenancy;
using GymApp.Modules.Communication.Domain.Entities;
using GymApp.Modules.Communication.Domain.Enums;
using GymApp.Modules.Communication.Infrastructure.Data;
using Microsoft.AspNetCore.Http.Features;
using Microsoft.AspNetCore.SignalR;
using Microsoft.Extensions.DependencyInjection;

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
        var groups = new JoinedGroups();
        using var hub = ActivatorUtilities.CreateInstance<ChatHub>(scope.ServiceProvider);
        hub.Context = new Connection(new ClaimsPrincipal(new ClaimsIdentity(token, "test")));
        hub.Groups = groups;
        await hub.OnConnectedAsync();
        await hub.JoinConversation(conversation);
        return groups.Names;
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

    private sealed class JoinedGroups : IGroupManager
    {
        public List<string> Names { get; } = new();

        public Task AddToGroupAsync(string connectionId, string groupName, CancellationToken cancellationToken = default)
        {
            Names.Add(groupName);
            return Task.CompletedTask;
        }

        public Task RemoveFromGroupAsync(string connectionId, string groupName, CancellationToken cancellationToken = default) =>
            Task.CompletedTask;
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
