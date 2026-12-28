using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Common.Infrastructure.Outbox;
using GymApp.Modules.Communication.Domain.Events;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.ValueObjects;
using GymApp.Tests.Integration.Abstractions;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.Communication;

/// <summary>The chat between a coach and a member: what each of them sees, and what nobody else does.</summary>
public sealed class CommunicationIntegrationTests : BaseIntegrationTest
{
    private const string Chats = "api/v1/communication/conversations";

    private readonly Guid _gym = Guid.NewGuid();
    private readonly Guid _coach = Guid.NewGuid();
    private readonly Guid _member = Guid.NewGuid();
    private readonly HttpClient _coachApp;
    private readonly HttpClient _memberApp;

    public CommunicationIntegrationTests(IntegrationTestWebAppFactory factory)
        : base(factory)
    {
        _coachApp = InGym(CreateTrainerClient(_coach, _gym));
        _memberApp = InGym(CreateTraineeClient(_member, _gym));
    }

    private HttpClient InGym(HttpClient client)
    {
        client.DefaultRequestHeaders.Add("X-Gym-Id", _gym.ToString());
        return client;
    }

    private async Task<Guid> OpenChatAsync(HttpClient opener, Guid with) =>
        (await opener.CreateAsync(Chats, new { GymId = _gym, Participant2 = with })).GetGuid();

    private static Task<JsonElement> WriteAsync(HttpClient writer, Guid chat, string text) =>
        writer.CreateAsync($"{Chats}/{chat}/messages", new { Content = text });

    private static async Task<List<string>> ReadMessagesAsync(HttpClient reader, Guid chat) =>
        (await reader.ReadAsync($"{Chats}/{chat}/messages")).GetProperty("items").Column<string>("content");

    private static async Task<JsonElement> InboxAsync(HttpClient reader) => (await reader.ReadAsync(Chats)).GetProperty("items");

    [Theory]
    [InlineData("GET " + Chats)]
    [InlineData("POST " + Chats)]
    [InlineData("GET " + Chats + "/11111111-1111-1111-1111-111111111111/messages")]
    [InlineData("POST " + Chats + "/11111111-1111-1111-1111-111111111111/messages")]
    [InlineData("PUT " + Chats + "/11111111-1111-1111-1111-111111111111/read")]
    [InlineData("POST api/v1/communication/broadcast")]
    [InlineData("GET api/v1/communication/notifications?page=1&pageSize=20")]
    [InlineData("GET api/v1/communication/notification-preferences")]
    public async Task Nothing_is_read_or_written_without_signing_in(string call)
    {
        var (method, url) = (call.Split(' ')[0], call.Split(' ')[1]);
        var request = new HttpRequestMessage(new HttpMethod(method), url);
        if (method != "GET")
            request.Content = JsonContent.Create(new { });

        (await HttpClient.SendAsync(request)).StatusCode.Should().Be(HttpStatusCode.Unauthorized);
    }

    [Fact]
    public async Task A_coach_and_a_member_share_one_chat_whoever_opens_it()
    {
        var chat = await OpenChatAsync(_coachApp, _member);

        (await OpenChatAsync(_memberApp, _coach)).Should().Be(chat);

        await WriteAsync(_coachApp, chat, "See you at 7");
        await WriteAsync(_memberApp, chat, "Ok coach");
        (await ReadMessagesAsync(_memberApp, chat)).Should().Equal("Ok coach", "See you at 7");
        (await _memberApp.ReadAsync($"{Chats}/{chat}/messages?page=2&pageSize=1")).GetProperty("items").Column<string>("content")
            .Should().Equal("See you at 7");
    }

    [Fact]
    public async Task The_inbox_counts_what_the_other_person_wrote_until_it_is_opened()
    {
        var chat = await OpenChatAsync(_coachApp, _member);
        await WriteAsync(_coachApp, chat, "Bring your card");
        await WriteAsync(_coachApp, chat, "And water");
        await WriteAsync(_memberApp, chat, "Sure");

        await UnreadShouldBeAsync(member: 2, coach: 1);
        (await InboxAsync(_memberApp))[0].GetProperty("lastMessage").GetProperty("content").GetString().Should().Be("Sure");

        (await _memberApp.PutAsync($"{Chats}/{chat}/read", null)).StatusCode.Should().Be(HttpStatusCode.NoContent);

        await UnreadShouldBeAsync(member: 0, coach: 1);
    }

    private async Task UnreadShouldBeAsync(int member, int coach)
    {
        (await InboxAsync(_memberApp)).Column<int>("unreadCount").Should().Equal(member);
        (await InboxAsync(_coachApp)).Column<int>("unreadCount").Should().Equal(coach);
    }

    [Fact]
    public async Task Both_see_who_they_talk_to_by_name()
    {
        var coach = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainer);
        var member = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainee, user => user.UpdateProfile(new UserProfile("Sara", "Samir", null, null, user.Language)));
        var (coachApp, memberApp) = (InGym(CreateTrainerClient(coach.Id, _gym)), InGym(CreateTraineeClient(member.Id, _gym)));
        var chat = await OpenChatAsync(coachApp, member.Id);
        await WriteAsync(coachApp, chat, "See you at 7");
        await WriteAsync(memberApp, chat, "Ok");

        var row = (await InboxAsync(coachApp))[0];
        row.GetProperty("participants").Column<string>("name").Should().BeEquivalentTo("Mona Adel", "Sara Samir");
        row.GetProperty("lastMessage").GetProperty("senderName").GetString().Should().Be("Sara Samir");
        (await memberApp.ReadAsync($"{Chats}/{chat}/messages")).GetProperty("items").Column<string>("senderName")
            .Should().Equal("Sara Samir", "Mona Adel");
    }

    [Fact]
    public async Task The_chat_written_to_last_is_on_top()
    {
        var first = await OpenChatAsync(_coachApp, _member);
        var second = await OpenChatAsync(_coachApp, Guid.NewGuid());
        await WriteAsync(_coachApp, second, "Hi");
        await WriteAsync(_coachApp, first, "Hello");

        (await InboxAsync(_coachApp)).Column<Guid>("id").Should().Equal(first, second);
        (await InboxAsync(_memberApp)).Column<Guid>("id").Should().Equal(new[] { first }, "the other chat is not theirs");
    }

    [Fact]
    public async Task Someone_who_is_not_in_the_chat_cannot_read_write_or_mark_it()
    {
        var chat = await OpenChatAsync(_coachApp, _member);
        await WriteAsync(_memberApp, chat, "My knee hurts");
        var stranger = InGym(CreateTraineeClient(gymId: _gym));

        var answers = new[]
        {
            await stranger.GetAsync($"{Chats}/{chat}/messages"),
            await stranger.PostAsJsonAsync($"{Chats}/{chat}/messages", new { Content = "Hi" }),
            await stranger.PutAsync($"{Chats}/{chat}/read", null),
        };

        answers.Should().OnlyContain(a => !a.IsSuccessStatusCode);
        (await answers[0].Content.ReadAsStringAsync()).Should().NotContain("knee");
        (await ReadMessagesAsync(_coachApp, chat)).Should().Equal("My knee hurts");
        await UnreadShouldBeAsync(member: 0, coach: 1);
    }

    [Fact]
    public async Task A_broadcast_lands_in_each_own_clients_chat_and_nowhere_else()
    {
        var chat = await OpenChatAsync(_memberApp, _coach);
        Guid second = Guid.NewGuid(), notHers = Guid.NewGuid();
        await GymSeed.WithMembersAsync(Factory.Services, _gym, _member, second, notHers);
        foreach (var client in new[] { _member, second })
            await CoachClientSeed.AssignPackageAsync(Scope.ServiceProvider, new(_gym, _coach, client));

        var sent = await _coachApp.PostAsJsonAsync("api/v1/communication/broadcast", new
        {
            GymId = _gym, SenderId = Guid.NewGuid(), Content = "Closed on Friday", RecipientIds = new[] { _member, second, notHers },
        });

        sent.StatusCode.Should().Be(HttpStatusCode.NoContent, await sent.Content.ReadAsStringAsync());
        (await ReadMessagesAsync(_memberApp, chat)).Should().Equal("Closed on Friday");
        (await InboxAsync(InGym(CreateTraineeClient(second, _gym)))).GetArrayLength().Should().Be(1);
        (await InboxAsync(InGym(CreateTraineeClient(notHers, _gym)))).GetArrayLength().Should().Be(0);
    }

    // Nothing listened to "a message was sent", so a member whose app was closed never knew.
    [Fact]
    public async Task A_sent_message_is_handed_over_to_ring_the_other_persons_phone()
    {
        var chat = await OpenChatAsync(_coachApp, _member);

        await WriteAsync(_coachApp, chat, "See you at 7");

        (await WhoHeardOfTheMessageAsync(chat)).Should().Contain("MessageSentDomainEventHandler");
    }

    private async Task<string> WhoHeardOfTheMessageAsync(Guid chat)
    {
        for (var attempt = 0; attempt < 60; attempt++)
        {
            using var scope = Factory.Services.CreateScope();
            var outbox = scope.ServiceProvider.GetRequiredService<OutboxDbContext>();
            var ids = outbox.OutboxMessages.Where(m => m.Type == nameof(MessageSentDomainEvent) && m.Content.Contains(chat.ToString())).Select(m => m.Id);
            var handler = await outbox.OutboxMessageConsumers.Where(c => ids.Contains(c.OutboxMessageId)).Select(c => c.Name).FirstOrDefaultAsync();
            if (handler is not null)
                return handler;
            await Task.Delay(500);
        }

        return "nobody";
    }
}
