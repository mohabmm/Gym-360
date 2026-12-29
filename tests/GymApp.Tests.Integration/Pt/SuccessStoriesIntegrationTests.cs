using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Infrastructure.Tenancy.Provisioning;
using GymApp.Common.Infrastructure.Tenancy.Registry;
using GymApp.Modules.Gyms.Application.Abstractions;
using GymApp.Modules.Gyms.Application.Contracts;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Tests.Integration.Abstractions;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.Pt;

/// <summary>
/// pt.success_stories over HTTP on a real SQL Server and media volume: a member uploads two real
/// progress photos, shares them with consent, staff approve, another member of the same coach sees
/// it (and its photos) first in the feed, and withdrawing hides it at once. Photos never leak to
/// other members while private.
/// </summary>
public sealed class SuccessStoriesIntegrationTests : BaseIntegrationTest
{
    private const string Stories = "api/v1/progress/stories";
    private static readonly byte[] Jpeg = { 0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46, 0x49, 0x46, 0x00, 0x01, 0x01, 0x00, 0x00, 0x01, 0xFF, 0xD9 };

    private readonly Guid _coachId = Guid.NewGuid();
    private readonly Guid _authorId = Guid.NewGuid();
    private readonly Guid _viewerId = Guid.NewGuid();
    private readonly Guid _deskId = Guid.NewGuid();
    private Guid _gymId;

    public SuccessStoriesIntegrationTests(IntegrationTestWebAppFactory factory)
        : base(factory) { }

    [Fact]
    public async Task Shared_story_shows_to_members_after_approval_and_disappears_when_withdrawn()
    {
        var desk = await GymWithTwoClientsAsync();
        var author = CreateTraineeClient(_authorId, _gymId);
        var viewer = CreateTraineeClient(_viewerId, _gymId);
        await EnableAsync(FeatureKeys.ProgressPhotos);

        // Flag off: sharing is refused.
        (await author.PostAsJsonAsync("api/v1/progress/stories", new { beforePhotoId = Guid.NewGuid(), afterPhotoId = Guid.NewGuid(), anonymous = false, consentText = "ok" }))
            .StatusCode.Should().Be(HttpStatusCode.Forbidden);
        await EnableAsync(FeatureKeys.PtSuccessStories);
        await AuthorJoinedAsync(daysAgo: 100);

        // Real uploads; a non-image is refused.
        var before = await UploadAsync(author, Jpeg, daysAgo: 90);
        var after = await UploadAsync(author, Jpeg, daysAgo: 6);
        var notImage = await UploadRawAsync(author, "hello"u8.ToArray(), daysAgo: 1);
        (await notImage.Content.ReadAsStringAsync()).Should().Contain("Media.UnsupportedType");

        // The author reads their photo back; another member can't.
        var own = await author.GetAsync($"api/v1/progress/photos/{before}/file");
        own.StatusCode.Should().Be(HttpStatusCode.OK);
        (await own.Content.ReadAsByteArrayAsync()).Should().Equal(Jpeg);
        (await viewer.GetAsync($"api/v1/progress/photos/{before}/file")).StatusCode.Should().Be(HttpStatusCode.NotFound);

        // Share with consent → pending; not visible yet.
        var submitted = await author.PostAsJsonAsync("api/v1/progress/stories", new
        {
            beforePhotoId = before, afterPhotoId = after, anonymous = false,
            consentText = "أوافق على مشاركة الصورتين مع أعضاء الجيم",
        });
        submitted.StatusCode.Should().Be(HttpStatusCode.OK);
        var story = await DataOf(submitted);
        var storyId = story.GetProperty("id").GetGuid();
        story.GetProperty("status").GetString().Should().Be("Pending");
        story.GetProperty("weeks").GetInt32().Should().Be(12);
        (await ListAsync(viewer, "api/v1/progress/stories")).Should().BeEmpty();
        (await viewer.GetAsync($"api/v1/progress/stories/{storyId}/before")).StatusCode.Should().Be(HttpStatusCode.NotFound);

        // One live story per member.
        (await author.PostAsJsonAsync("api/v1/progress/stories", new { beforePhotoId = before, afterPhotoId = after, anonymous = true, consentText = "ok" }))
            .StatusCode.Should().Be(HttpStatusCode.Conflict);

        // A trainee can't approve; staff see it pending and approve.
        (await author.PostAsync($"api/v1/progress/stories/{storyId}/approve", null)).StatusCode.Should().Be(HttpStatusCode.Forbidden);
        var toReview = (await ListAsync(desk, "api/v1/progress/stories/pending")).Single(s => s.GetProperty("id").GetGuid() == storyId);
        toReview.GetProperty("withGymSince").GetString().Should().NotBeNullOrEmpty("the staff read how much of it happened here");
        (await desk.PostAsync($"api/v1/progress/stories/{storyId}/approve", null)).StatusCode.Should().Be(HttpStatusCode.OK);

        // The viewer (same coach) sees it first, and can load its photos.
        var feed = await ListAsync(viewer, "api/v1/progress/stories");
        feed.Should().ContainSingle();
        feed[0].GetProperty("isSameCoach").GetBoolean().Should().BeTrue();
        (await viewer.GetAsync($"api/v1/progress/stories/{storyId}/after")).StatusCode.Should().Be(HttpStatusCode.OK);
        (await ListAsync(author, "api/v1/progress/stories")).Should().BeEmpty("members don't see their own story in the feed");

        // Withdraw: gone at once.
        (await author.DeleteAsync($"api/v1/progress/stories/{storyId}")).StatusCode.Should().Be(HttpStatusCode.OK);
        (await ListAsync(viewer, "api/v1/progress/stories")).Should().BeEmpty();
        (await viewer.GetAsync($"api/v1/progress/stories/{storyId}/after")).StatusCode.Should().Be(HttpStatusCode.NotFound);
        (await ListAsync(author, "api/v1/progress/stories/mine"))[0].GetProperty("status").GetString().Should().Be("Withdrawn");

        // Two photos of one day are a story too; it just has no weeks to show.
        var sameDay = await UploadAsync(author, Jpeg, daysAgo: 6);
        var again = await author.PostAsJsonAsync("api/v1/progress/stories", new { beforePhotoId = after, afterPhotoId = sameDay, anonymous = false, consentText = "أوافق" });
        again.StatusCode.Should().Be(HttpStatusCode.OK);
        (await DataOf(again)).GetProperty("weeks").GetInt32().Should().Be(0);
    }

    private async Task AuthorJoinedAsync(int daysAgo)
    {
        using var scope = Factory.Services.CreateScope();
        await scope.ServiceProvider.GetRequiredService<IGymMemberDirectory>().RegisterAsync(
            new GymMemberRegistration(_gymId, _authorId) { JoinedAt = DateTime.UtcNow.AddDays(-daysAgo) }, CancellationToken.None);
        await scope.ServiceProvider.GetRequiredService<IGymsUnitOfWork>().SaveChangesAsync();
    }

    // What the member agreed to is what others are shown: which photo is which, no name when they
    // hid it, nothing once the gym said no or they deleted one of the two photos.
    [Fact]
    public async Task A_story_is_shown_only_as_its_member_agreed()
    {
        var (desk, author, viewer) = await GymWithStoriesAsync();
        byte[] before = [.. Jpeg, 1], after = [.. Jpeg, 2];
        var photo = await UploadAsync(author, before, daysAgo: 40);
        var pair = new { beforePhotoId = photo, afterPhotoId = await UploadAsync(author, after, daysAgo: 2), anonymous = true, consentText = "أوافق" };

        var refused = await ShareAsync(author, pair);
        (await desk.PostAsync($"{Stories}/{refused}/reject", null)).StatusCode.Should().Be(HttpStatusCode.OK);
        (await ListAsync(viewer, Stories)).Should().BeEmpty();
        (await ListAsync(author, $"{Stories}/mine")).Single().GetProperty("status").GetString().Should().Be("Rejected");

        var shown = await ShareAsync(author, pair);
        (await desk.PostAsync($"{Stories}/{shown}/approve", null)).StatusCode.Should().Be(HttpStatusCode.OK);
        (await ListAsync(viewer, Stories)).Single().GetProperty("displayName").ValueKind.Should().Be(JsonValueKind.Null);
        (await viewer.GetByteArrayAsync($"{Stories}/{shown}/before")).Should().Equal(before);
        (await viewer.GetByteArrayAsync($"{Stories}/{shown}/after")).Should().Equal(after);

        (await viewer.DeleteAsync($"api/v1/progress/photos/{photo}")).IsSuccessStatusCode.Should().BeFalse("it is not theirs");
        (await author.DeleteAsync($"api/v1/progress/photos/{photo}")).StatusCode.Should().Be(HttpStatusCode.NoContent);
        (await ListAsync(viewer, Stories)).Should().BeEmpty();
        (await viewer.GetAsync($"{Stories}/{shown}/after")).StatusCode.Should().Be(HttpStatusCode.NotFound);
        (await ListAsync(author, $"api/v1/progress/photos?gymId={_gymId}&page=1&pageSize=10")).Should().ContainSingle();
    }

    // D-39: approved by mistake, or somebody else in the picture: only the member could remove it.
    [Fact]
    public async Task The_owner_takes_down_a_story_members_see_and_the_member_is_told()
    {
        var (desk, author, viewer) = await GymWithStoriesAsync();
        var owner = CreateGymOwnerClient(gymId: _gymId);
        var pair = new
        {
            beforePhotoId = await UploadAsync(author, [.. Jpeg, 1], daysAgo: 40),
            afterPhotoId = await UploadAsync(author, [.. Jpeg, 2], daysAgo: 2), anonymous = false, consentText = "أوافق",
        };
        var story = await ShareAsync(author, pair);
        (await owner.PostAsync($"{Stories}/{story}/approve", null)).EnsureSuccessStatusCode();
        (await ListAsync(owner, Stories)).Should().ContainSingle();

        Task<HttpResponseMessage> TakeDown(HttpClient by) => by.PostAsJsonAsync($"{Stories}/{story}/take-down", new { reason = "صورة لحد تاني" });
        (await TakeDown(desk)).StatusCode.Should().Be(HttpStatusCode.Forbidden);
        (await TakeDown(author)).StatusCode.Should().Be(HttpStatusCode.Forbidden);
        (await TakeDown(CreateGymOwnerClient(gymId: Guid.NewGuid()))).StatusCode.Should().Be(HttpStatusCode.NotFound);
        (await TakeDown(owner)).StatusCode.Should().Be(HttpStatusCode.OK);
        (await owner.PostAsync($"{Stories}/{story}/take-down", null)).StatusCode.Should().Be(HttpStatusCode.OK, "pressed twice");

        (await ListAsync(viewer, Stories)).Should().BeEmpty();
        (await viewer.GetAsync($"{Stories}/{story}/after")).StatusCode.Should().Be(HttpStatusCode.NotFound);
        await ApiCalls.EventuallyAsync(async () => await NoticesAsync(author, "صورة لحد تاني") == 1, "one notice with the gym's words");
        await ShareAsync(author, pair);
    }

    // D-40: reception, who has no page for stories, was told; the owner, who has it, never.
    [Fact]
    public async Task The_owner_hears_of_a_new_story_and_reception_does_not()
    {
        var (_, author, _) = await GymWithStoriesAsync();
        var ownerId = await OwnerAccountAsync();
        var owner = CreateGymOwnerClient(ownerId, _gymId);
        await owner.PostAsJsonAsync($"api/v1/gyms/{_gymId}/staff", new { userId = _deskId, role = "Receptionist" });

        await ShareAsync(author, new
        {
            beforePhotoId = await UploadAsync(author, [.. Jpeg, 1], daysAgo: 40),
            afterPhotoId = await UploadAsync(author, [.. Jpeg, 2], daysAgo: 2), anonymous = false, consentText = "أوافق",
        });

        await ApiCalls.EventuallyAsync(async () => await NoticesAsync(owner, "قبل وبعد") == 1, "the owner decides about it");
        (await NoticesAsync(CreateStaffClient(_deskId, _gymId), "قبل وبعد")).Should().Be(0);
    }

    private async Task<Guid> OwnerAccountAsync()
    {
        using var scope = Factory.Services.CreateScope();
        var gym = await scope.ServiceProvider.GetRequiredService<TenantRegistryDbContext>().Gyms.SingleAsync(g => g.GymId == _gymId);
        return (await AccountSeed.CreateAsync(Factory.Services, UserRole.GymOwner, u => u.LinkToOwner(gym.OwnerId))).Id;
    }

    private static async Task<int> NoticesAsync(HttpClient person, string words) =>
        (await person.GetDataAsync("api/v1/communication/notifications?page=1&pageSize=50")).GetProperty("items").EnumerateArray()
            .Count(n => n.GetProperty("body").GetString()!.Contains(words));

    /// <summary>A gym with stories on, its desk and two members of one coach.</summary>
    private async Task<(HttpClient Desk, HttpClient Author, HttpClient Viewer)> GymWithStoriesAsync()
    {
        var desk = await GymWithTwoClientsAsync();
        await EnableAsync(FeatureKeys.ProgressPhotos);
        await EnableAsync(FeatureKeys.PtSuccessStories);
        return (desk, CreateTraineeClient(_authorId, _gymId), CreateTraineeClient(_viewerId, _gymId));
    }

    /// <summary>The author and the viewer are members of one gym, each on a trial with the same coach. Answers its desk.</summary>
    private async Task<HttpClient> GymWithTwoClientsAsync()
    {
        _gymId = await PtTestGym.RegisterAsync(Factory.Services, _authorId);
        await PtTestGym.AddMemberAsync(Factory.Services, _gymId, _viewerId);
        var desk = CreateStaffClient(_deskId, _gymId);
        await AssignTrialAsync(desk, _authorId);
        await AssignTrialAsync(desk, _viewerId);
        return desk;
    }

    private static async Task<Guid> ShareAsync(HttpClient author, object story)
    {
        var sent = await author.PostAsJsonAsync(Stories, story);
        sent.StatusCode.Should().Be(HttpStatusCode.OK, await sent.Content.ReadAsStringAsync());
        return (await DataOf(sent)).GetProperty("id").GetGuid();
    }

    [Fact]
    public async Task Schema_patch_adds_stories_table_and_photo_storage_key_to_old_gym_schemas_idempotently()
    {
        using var scope = Factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<TenantRegistryDbContext>().Database;
        var schema = $"g{Random.Shared.Next(900000, 999999)}_progress";

        await db.ExecuteSqlRawAsync($@"
EXEC('CREATE SCHEMA [{schema}]');
CREATE TABLE [{schema}].[progress_photos] (Id uniqueidentifier NOT NULL PRIMARY KEY);
INSERT INTO [{schema}].[progress_photos] VALUES (NEWID());");
        await db.ExecuteSqlRawAsync(SuccessStoriesSchemaPatch.Sql);
        await db.ExecuteSqlRawAsync(SuccessStoriesSchemaPatch.Sql); // second deploy: no-op

        (await db.SqlQueryRaw<int>(
            "SELECT COUNT(*) AS Value FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA = {0} AND TABLE_NAME = 'progress_photos' AND COLUMN_NAME = 'StorageKey'",
            schema).SingleAsync()).Should().Be(1);
        (await db.SqlQueryRaw<int>(
            "SELECT COUNT(*) AS Value FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = {0} AND TABLE_NAME = 'success_stories'",
            schema).SingleAsync()).Should().Be(1);
        (await db.SqlQueryRaw<int>($"SELECT COUNT(*) AS Value FROM [{schema}].[progress_photos]").SingleAsync()).Should().Be(1);
    }

    private async Task AssignTrialAsync(HttpClient desk, Guid memberId)
    {
        (await desk.PostAsJsonAsync("api/v1/billing/packages/quick-assign", new
        {
            gymId = _gymId, trainerId = _coachId, memberId,
            sessionCount = 3, assignedBy = _deskId, isTrial = true,
        })).StatusCode.Should().Be(HttpStatusCode.Created);
    }

    private async Task<Guid> UploadAsync(HttpClient client, byte[] bytes, int daysAgo)
    {
        var response = await UploadRawAsync(client, bytes, daysAgo);
        response.StatusCode.Should().Be(HttpStatusCode.Created, await response.Content.ReadAsStringAsync());
        return (await DataOf(response)).GetProperty("id").GetGuid();
    }

    private static Task<HttpResponseMessage> UploadRawAsync(HttpClient client, byte[] bytes, int daysAgo)
    {
        var file = new ByteArrayContent(bytes);
        file.Headers.ContentType = new MediaTypeHeaderValue("image/jpeg");
        var form = new MultipartFormDataContent
        {
            { file, "file", "photo.jpg" },
            { new StringContent("Front"), "angle" },
            { new StringContent(DateOnly.FromDateTime(DateTime.UtcNow.AddDays(-daysAgo)).ToString("yyyy-MM-dd")), "date" },
        };
        return client.PostAsync("api/v1/progress/photos/upload", form);
    }

    private async Task EnableAsync(string key)
    {
        using var scope = Factory.Services.CreateScope();
        var admin = scope.ServiceProvider.GetRequiredService<IFeatureFlagAdminService>();
        (await admin.SetOverrideAsync(_gymId, new FlagOverrideChange(key, true, "test"), new AdminActor(Guid.NewGuid(), "test")))
            .IsSuccess.Should().BeTrue();
    }

    private static async Task<List<JsonElement>> ListAsync(HttpClient client, string url)
    {
        var response = await client.GetAsync(url);
        response.StatusCode.Should().Be(HttpStatusCode.OK, await response.Content.ReadAsStringAsync());
        var data = await DataOf(response);
        return (data.ValueKind == JsonValueKind.Array ? data : data.GetProperty("items")).EnumerateArray().ToList();
    }

    private static async Task<JsonElement> DataOf(HttpResponseMessage response) =>
        JsonDocument.Parse(await response.Content.ReadAsStringAsync()).RootElement.GetProperty("data").Clone();
}
