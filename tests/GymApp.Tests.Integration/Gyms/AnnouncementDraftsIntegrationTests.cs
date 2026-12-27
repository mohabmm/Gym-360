using System.Net.Http.Json;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Tests.Integration.Abstractions;
using GymApp.Tests.Integration.Pt;

namespace GymApp.Tests.Integration.Gyms;

/// <summary>
/// GET /gyms/{gymId}/announcements over HTTP: the member app's news list and the staff's list are
/// the same address, and only the staff may see what is not published.
/// </summary>
public sealed class AnnouncementDraftsIntegrationTests : BaseIntegrationTest
{
    private const string Published = "Pool is open";
    private const string Draft = "Next week's offer";

    private readonly Guid _memberId = Guid.NewGuid();
    private Guid _gymId;

    public AnnouncementDraftsIntegrationTests(IntegrationTestWebAppFactory factory)
        : base(factory) { }

    public override async Task InitializeAsync()
    {
        _gymId = await PtTestGym.RegisterAsync(Factory.Services, _memberId, FeatureRegistry.BusinessPreset);
        await PostAsync(Published, isDraft: false);
        await PostAsync(Draft, isDraft: true);
    }

    [Fact]
    public async Task A_member_and_a_coach_get_only_the_published_announcement()
    {
        (await TitlesSeenByAsync(CreateTraineeClient(_memberId, _gymId))).Should().Equal(Published);
        (await TitlesSeenByAsync(CreateTrainerClient(Guid.NewGuid(), _gymId))).Should().Equal(Published);
    }

    [Fact]
    public async Task The_gyms_staff_still_get_their_drafts()
    {
        (await TitlesSeenByAsync(CreateStaffClient(Guid.NewGuid(), _gymId))).Should().BeEquivalentTo(Published, Draft);
        (await TitlesSeenByAsync(Owner)).Should().BeEquivalentTo(Published, Draft);
    }

    private HttpClient Owner => CreateGymOwnerClient(gymId: _gymId);

    private string Announcements => $"api/v1/gyms/{_gymId}/announcements";

    // The site saves a draft the same way: post it, then switch it off.
    private async Task PostAsync(string title, bool isDraft)
    {
        var created = await Owner.PostAsJsonAsync(
            Announcements, new { title, content = "Details at the desk", category = "General", targetAudience = "All" });
        created.EnsureSuccessStatusCode();
        if (!isDraft)
            return;

        var listed = await PtTestGym.DataAsync(Owner, $"{Announcements}?page=1&pageSize=20");
        var id = listed.GetProperty("items").EnumerateArray()
            .Single(a => a.GetProperty("title").GetString() == title).GetProperty("id").GetGuid();
        (await Owner.PutAsJsonAsync($"{Announcements}/{id}", new { isActive = false })).EnsureSuccessStatusCode();
    }

    private async Task<List<string?>> TitlesSeenByAsync(HttpClient client)
    {
        var page = await PtTestGym.DataAsync(client, $"{Announcements}?page=1&pageSize=20");
        page.GetProperty("totalCount").GetInt32().Should().Be(page.GetProperty("items").GetArrayLength());
        return page.GetProperty("items").EnumerateArray().Select(a => a.GetProperty("title").GetString()).ToList();
    }
}
