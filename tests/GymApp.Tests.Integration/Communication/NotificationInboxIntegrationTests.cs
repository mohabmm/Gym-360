using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Modules.Communication.Domain.Entities;
using GymApp.Modules.Communication.Domain.Enums;
using GymApp.Modules.Communication.Domain.ValueObjects;
using GymApp.Modules.Communication.Infrastructure.Data;
using GymApp.Modules.Communication.Application.Contracts;
using GymApp.Tests.Integration.Abstractions;

namespace GymApp.Tests.Integration.Communication;

/// <summary>A person's own notifications, switches and phones, as kept in the real database.</summary>
public sealed class NotificationInboxIntegrationTests : BaseIntegrationTest
{
    private const string Inbox = "api/v1/communication/notifications";
    private const string Preferences = "api/v1/communication/notification-preferences";
    private const string Phones = "api/v1/notifications/device-tokens";

    private readonly Guid _gym = Guid.NewGuid();
    private readonly Guid _member = Guid.NewGuid();
    private readonly HttpClient _app;

    public NotificationInboxIntegrationTests(IntegrationTestWebAppFactory factory)
        : base(factory) => _app = CreateTraineeClient(_member, _gym);

    private async Task<Guid> ReceiveAsync(string title, Guid? person = null, Guid? gym = null)
    {
        var notification = Notification.CreateLocalized(
            new NotificationDetails { UserId = person ?? _member, Type = NotificationType.Announcement, GymId = gym },
            new NotificationText($"ع {title}", "نص", title, "body"));
        var db = GetService<CommunicationDbContext>();
        db.Notifications.Add(notification);
        await db.SaveChangesAsync();
        return notification.Id;
    }

    private async Task<List<string>> TitlesAsync(string query = "page=1&pageSize=20") =>
        (await _app.ReadAsync($"{Inbox}?{query}")).GetProperty("items").Column<string>("title");

    private async Task<int> UnreadAsync(string query = "") =>
        (await _app.ReadAsync($"{Inbox}/unread-count{query}")).GetProperty("unreadNotifications").GetInt32();

    [Fact]
    public async Task The_list_is_the_persons_own_newest_first_in_arabic_or_english()
    {
        await ReceiveAsync("Old");
        await ReceiveAsync("New");
        await ReceiveAsync("Not yours", person: Guid.NewGuid());

        (await TitlesAsync()).Should().Equal("ع New", "ع Old");

        _app.DefaultRequestHeaders.AcceptLanguage.ParseAdd("en-US");
        (await TitlesAsync("page=2&pageSize=1")).Should().Equal("Old");
    }

    // Page 0 was a server error: SQL Server refuses a negative offset and an empty page.
    [Theory]
    [InlineData("page=0&pageSize=20")]
    [InlineData("page=1&pageSize=0")]
    public async Task A_page_that_does_not_exist_is_answered_with_the_nearest_one(string query)
    {
        await ReceiveAsync("Hello");

        (await TitlesAsync(query)).Should().Equal("ع Hello");
    }

    [Fact]
    public async Task One_gyms_list_leaves_out_another_gyms_and_keeps_the_ones_of_no_gym()
    {
        await ReceiveAsync("Here", gym: _gym);
        await ReceiveAsync("Everywhere");
        await ReceiveAsync("Elsewhere", gym: Guid.NewGuid());

        (await TitlesAsync($"page=1&pageSize=20&gymId={_gym}")).Should().Equal("ع Everywhere", "ع Here");
        (await UnreadAsync($"?gymId={_gym}")).Should().Be(2);
        (await UnreadAsync()).Should().Be(3);
    }

    [Fact]
    public async Task The_badge_goes_down_when_the_person_reads_and_not_when_someone_else_tries()
    {
        var first = await ReceiveAsync("One");
        await ReceiveAsync("Two");
        var othersUnread = await ReceiveAsync("Theirs", person: Guid.NewGuid());

        (await CreateTraineeClient().PutAsync($"{Inbox}/{first}/read", null)).StatusCode.Should().Be(HttpStatusCode.NotFound);
        (await UnreadAsync()).Should().Be(2);

        await _app.PutAsync($"{Inbox}/{first}/read", null).DataAsync();
        (await UnreadAsync()).Should().Be(1);

        await _app.PutAsync($"{Inbox}/read-all", null).DataAsync();
        (await UnreadAsync()).Should().Be(0);
        GetService<CommunicationDbContext>().Notifications.Single(n => n.Id == othersUnread).IsRead.Should().BeFalse();
    }

    private async Task<bool> PushIsOnAsync(string type, Guid? gym = null)
    {
        var saved = await _app.ReadAsync($"{Preferences}?gymId={gym ?? _gym}");
        return saved.GetProperty("preferences").EnumerateArray()
            .Single(p => p.GetProperty("notificationType").GetString() == type).GetProperty("pushEnabled").GetBoolean();
    }

    private Task<JsonElement> SwitchAsync(string type, bool on) => _app.PutAsJsonAsync(Preferences, new
    {
        GymId = _gym,
        Preferences = new[] { new { NotificationType = type, PushEnabled = on, InAppEnabled = true } },
        QuietHoursStart = "23:00:00",
        QuietHoursEnd = "07:30:00",
    }).DataAsync();

    [Fact]
    public async Task A_switch_stays_where_the_person_left_it_and_moves_no_other()
    {
        (await PushIsOnAsync("Announcement")).Should().BeTrue("everything is on until switched off");

        await SwitchAsync("Announcement", on: false);
        await SwitchAsync("Message", on: false);
        await SwitchAsync("Message", on: true);

        (await PushIsOnAsync("Announcement")).Should().BeFalse();
        (await PushIsOnAsync("Message")).Should().BeTrue();
        (await PushIsOnAsync("SessionReminder")).Should().BeTrue();
        (await PushIsOnAsync("Announcement", gym: Guid.NewGuid())).Should().BeTrue("it was switched off in this gym only");
        (await _app.ReadAsync($"{Preferences}?gymId={_gym}")).GetProperty("quietHoursEnd").GetString().Should().Be("07:30:00");
    }

    private Task<IReadOnlyList<string>> PhonesOfAsync(Guid person) => GetService<IFcmTokenStore>().GetTokensForUserAsync(person);

    [Fact]
    public async Task A_phone_rings_only_for_the_person_signed_in_on_it()
    {
        var phone = $"phone-{Guid.NewGuid():N}";
        var (next, bystander) = (Guid.NewGuid(), Guid.NewGuid());
        await CreateTraineeClient(bystander, _gym).CreateAsync(Phones, new { Token = $"other-{phone}", Platform = "ios" });
        await _app.CreateAsync(Phones, new { Token = phone, Platform = "ios" });
        await _app.CreateAsync(Phones, new { Token = phone, Platform = "ios" });
        (await PhonesOfAsync(_member)).Should().Equal(phone);

        await CreateTraineeClient(next, _gym).CreateAsync(Phones, new { Token = phone, Platform = "android" });
        (await PhonesOfAsync(_member)).Should().BeEmpty("the next person signed in on the same phone");
        (await PhonesOfAsync(next)).Should().Equal(phone);
        (await PhonesOfAsync(bystander)).Should().Equal(new[] { $"other-{phone}" }, "nobody touched this one");

        await SignOutAsync(_app, phone);
        (await PhonesOfAsync(next)).Should().Equal(new[] { phone }, "someone else's sign-out does not silence this phone");
        await SignOutAsync(CreateTraineeClient(next, _gym), phone);
        (await PhonesOfAsync(next)).Should().BeEmpty();
    }

    private static Task<JsonElement> SignOutAsync(HttpClient app, string phone) =>
        app.SendAsync(new HttpRequestMessage(HttpMethod.Delete, Phones) { Content = JsonContent.Create(new { Token = phone }) }).DataAsync();
}
