using GymApp.Modules.Communication.Application.Contracts;
using GymApp.Modules.Communication.Domain.Entities;
using GymApp.Modules.Communication.Domain.Enums;
using GymApp.Modules.Communication.Domain.Repositories;
using GymApp.Modules.Communication.Domain.ValueObjects;
using GymApp.Modules.Communication.Infrastructure.Data;
using GymApp.Tests.Integration.Abstractions;

namespace GymApp.Tests.Integration.Records;

/// <summary>Chats and notices reach the people they are for, on their own phones.</summary>
public sealed class ChatAndNoticeRecordsTests : RecordsTest
{
    private readonly RecordShelf _shelf;

    public ChatAndNoticeRecordsTests(IntegrationTestWebAppFactory factory) : base(factory) => _shelf = RecordShelf.Of<CommunicationDbContext>(factory);

    private Conversation Chat(Guid other, params (Guid From, string Text)[] messages)
    {
        var chat = Conversation.Create(Gym, ConversationType.Direct, [Member, other]);
        foreach (var (from, text) in messages)
            chat.SendMessage(from, text).IsSuccess.Should().BeTrue();
        return chat;
    }

    [Fact]
    public async Task A_persons_chats_are_theirs_with_the_latest_talk_on_top()
    {
        var chats = GetService<IConversationRepository>();
        var quiet = await _shelf.PutAsync(() => Chat(Coach), (nameof(Conversation.CreatedAt), Noon.AddDays(1)), (nameof(Conversation.LastMessageAt), null));
        var busy = await _shelf.PutAsync(() => Chat(Another), (nameof(Conversation.LastMessageAt), Noon.AddDays(2)), (nameof(Conversation.CreatedAt), Noon.AddDays(-9)));
        var old = await _shelf.PutAsync(() => Chat(Another), (nameof(Conversation.LastMessageAt), Noon));
        await _shelf.PutNeighboursAsync(() => Chat(Coach), (nameof(Conversation.GymId), Another));
        await _shelf.PutAsync(() => Conversation.Create(Gym, ConversationType.Direct, [Coach, Another]));

        var (first, total) = await chats.GetByUserAsync(Gym, Member, new PageRequest(1, 2));
        (first.Select(chat => chat.Id), total).Should().BeEquivalentTo((new[] { busy.Id, quiet.Id }, 3), options => options.WithStrictOrdering());
        (await chats.GetByUserAsync(Gym, Member, new PageRequest(2, 2))).Items.Select(chat => chat.Id).Should().Equal(old.Id);
        (await chats.GetByParticipantsAsync(Gym, Coach, Member))!.Id.Should().Be(quiet.Id);
        (await chats.GetByParticipantsAsync(Gym, Member, Another)).Should().BeNull();
        (await chats.GetParticipantIdsAsync(quiet.Id)).Should().BeEquivalentTo([Member, Coach]);
        (await chats.GetParticipantIdsAsync(Another)).Should().BeNull();
    }

    [Fact]
    public async Task Unread_counts_what_others_wrote_and_i_have_not_opened()
    {
        var chats = GetService<IConversationRepository>();
        var chat = await _shelf.PutAsync(() => Chat(Coach, (Coach, "Come at six"), (Coach, "Bring water"), (Member, "ok")));
        var other = await _shelf.PutAsync(() => Chat(Coach, (Coach, "elsewhere")));

        (await chats.GetUnreadCountsByConversationAsync([chat.Id, chat.Id], Member)).Should().Equal(new Dictionary<Guid, int> { [chat.Id] = 2 });
        (await chats.GetUnreadCountsByConversationAsync([chat.Id, other.Id], Coach)).Should().Equal(new Dictionary<Guid, int> { [chat.Id] = 1 });
        (await chats.GetUnreadCountsByConversationAsync([], Member)).Should().BeEmpty();
    }

    private Notification Notice(Guid? gym) =>
        Notification.Create(new NotificationDetails { UserId = Member, Type = NotificationType.General, GymId = gym }, "Booked", "Sunday at six");

    [Fact]
    public async Task The_bell_holds_my_notices_of_this_gym_and_the_general_ones()
    {
        var notices = GetService<INotificationRepository>();
        (string, object?) At(int day) => (nameof(Notification.CreatedAt), Noon.AddDays(day));
        var here = await _shelf.PutAsync(() => Notice(Gym), At(1));
        var general = await _shelf.PutAsync(() => Notice(null), At(2));
        var elsewhere = await _shelf.PutAsync(() => Notice(Another), At(3));
        var read = await _shelf.PutAsync(() => Notice(Gym), At(0), (nameof(Notification.IsRead), true));
        var someoneElses = await _shelf.PutAsync(() => Notice(Gym), (nameof(Notification.UserId), Another));
        async Task<IEnumerable<Guid>> BellAsync(Guid? gym, int page = 1, int size = 20) =>
            (await notices.GetByUserAsync(Member, gym, new PageRequest(page, size))).Select(notice => notice.Id);

        (await BellAsync(Gym)).Should().Equal(general.Id, here.Id, read.Id);
        (await BellAsync(null)).Should().Equal(elsewhere.Id, general.Id, here.Id, read.Id);
        (await BellAsync(Gym, page: 2, size: 2)).Should().Equal(read.Id);
        (await notices.GetUnreadCountAsync(Member, Gym)).Should().Be(2);
        (await notices.GetUnreadCountAsync(Member)).Should().Be(3);

        await notices.MarkAllReadAsync(Member);

        (await notices.GetUnreadCountAsync(Member)).Should().Be(0);
        (await notices.GetUnreadCountAsync(someoneElses.UserId)).Should().Be(1);
    }

    [Fact]
    public async Task What_i_want_to_hear_about_is_kept_per_gym()
    {
        NotificationPreference Choice() => NotificationPreference.Create(Member, Gym);
        var here = await _shelf.PutAsync(Choice);
        var general = await _shelf.PutAsync(Choice, (nameof(NotificationPreference.GymId), null));
        await _shelf.PutNeighboursAsync(Choice, (nameof(NotificationPreference.UserId), Another));
        var choices = GetService<INotificationPreferenceRepository>();

        (await choices.GetByUserAsync(Member, Gym))!.Id.Should().Be(here.Id);
        (await choices.GetByUserAsync(Member))!.Id.Should().Be(general.Id);
        (await choices.GetByUserAsync(Member, Another)).Should().BeNull();
        (await choices.ListByUserAsync(Member)).Select(choice => choice.Id).Should().BeEquivalentTo([here.Id, general.Id]);
    }

    [Fact]
    public async Task A_phone_handed_to_someone_else_stops_getting_the_first_persons_notices()
    {
        var phones = GetService<IFcmTokenStore>();
        var (phone, tablet) = ($"phone-{Member}", $"tablet-{Member}");
        await phones.RegisterTokenAsync(Member, phone, "Ios");
        await phones.RegisterTokenAsync(Member, tablet, "Android");
        await phones.RegisterTokenAsync(Member, phone, "Ios");
        (await phones.GetTokensForUserAsync(Member)).Should().BeEquivalentTo([phone, tablet], "opening the app again is not a second phone");

        await phones.RegisterTokenAsync(Coach, phone, "Ios");
        (await phones.GetTokensForUserAsync(Member)).Should().Equal(tablet);
        (await phones.GetTokensForUserAsync(Coach)).Should().Equal(phone);

        await phones.RemoveTokenAsync(Member, phone);
        (await phones.GetTokensForUserAsync(Coach)).Should().Equal(phone);
        await phones.RemoveTokenAsync(Coach, phone);
        (await phones.GetTokensForUserAsync(Coach)).Should().BeEmpty();
    }
}
