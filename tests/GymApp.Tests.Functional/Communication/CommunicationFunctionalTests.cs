using System.Net;
using System.Net.Http.Json;
using GymApp.Tests.Functional.Abstractions;

namespace GymApp.Tests.Functional.Communication;

public sealed class CommunicationFunctionalTests : BaseFunctionalTest
{
    public CommunicationFunctionalTests(FunctionalTestWebAppFactory factory)
        : base(factory) { }

    private const string ConversationsUrl = "api/v1/communication/conversations";
    private const string BroadcastUrl = "api/v1/communication/broadcast";

    private static string ConversationsForUserUrl(Guid userId) =>
        $"{ConversationsUrl}?userId={userId}&gymId={Guid.NewGuid()}";

    private static string NotificationsForUserUrl(Guid userId) =>
        $"api/v1/communication/notifications?userId={userId}";

    private static object ConversationBody(Guid initiatorId) => new
    {
        GymId = Guid.NewGuid(),
        InitiatorId = initiatorId,
        ParticipantId = Guid.NewGuid(),
        Type = "direct"
    };

    private static object BroadcastBody(Guid gymId, string content) => new
    {
        GymId = gymId,
        SenderId = Guid.NewGuid(),
        Content = content,
        TargetAudience = "all"
    };

    #region Conversations

    [Fact]
    public async Task CreateConversation_NoToken_Returns401() =>
        AssertStatusCode(
            await AnonymousClient.PostAsJsonAsync(ConversationsUrl, ConversationBody(Guid.NewGuid())),
            HttpStatusCode.Unauthorized);

    [Fact]
    public async Task GetConversations_NoToken_Returns401() =>
        AssertStatusCode(
            await AnonymousClient.GetAsync(ConversationsForUserUrl(Guid.NewGuid())),
            HttpStatusCode.Unauthorized);

    #endregion

    #region Messages

    [Fact]
    public async Task SendMessage_NoToken_Returns401()
    {
        // Arrange
        var conversationId = Guid.NewGuid();

        // Act
        var response = await AnonymousClient.PostAsJsonAsync(
            $"api/v1/communication/conversations/{conversationId}/messages",
            new { ConversationId = conversationId, SenderId = Guid.NewGuid(), Content = "Test", MessageType = "text" });

        // Assert
        AssertStatusCode(response, HttpStatusCode.Unauthorized);
    }

    [Fact]
    public async Task GetMessages_NoToken_Returns401()
    {
        // Act
        var response = await AnonymousClient.GetAsync(
            $"api/v1/communication/conversations/{Guid.NewGuid()}/messages?page=1&pageSize=20");

        // Assert
        AssertStatusCode(response, HttpStatusCode.Unauthorized);
    }

    #endregion

    #region Notifications

    [Fact]
    public async Task GetNotifications_NoToken_Returns401() =>
        AssertStatusCode(
            await AnonymousClient.GetAsync(NotificationsForUserUrl(Guid.NewGuid())),
            HttpStatusCode.Unauthorized);

    #endregion

    #region Broadcast

    [Fact]
    public async Task Broadcast_NoToken_Returns401() =>
        AssertStatusCode(
            await AnonymousClient.PostAsJsonAsync(BroadcastUrl, BroadcastBody(Guid.NewGuid(), "Test broadcast")),
            HttpStatusCode.Unauthorized);

    #endregion
}
