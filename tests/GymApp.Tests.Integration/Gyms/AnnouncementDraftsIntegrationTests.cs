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

    // Drafts have no date, so they came after everything ever published: a gym with a page of news never saw them again.
    [Fact]
    public async Task What_is_not_published_yet_comes_first_then_the_newest_news()
    {
        await PostAsync("Gym closes early", isDraft: false);

        (await TitlesSeenByAsync(Owner)).Should().Equal(Draft, "Gym closes early", Published);

        var first = await PtTestGym.DataAsync(Owner, $"{Announcements}?page=1&pageSize=1");
        first.GetProperty("items")[0].GetProperty("title").GetString().Should().Be(Draft);
        var second = await PtTestGym.DataAsync(Owner, $"{Announcements}?page=2&pageSize=1");
        second.GetProperty("items")[0].GetProperty("title").GetString().Should().Be("Gym closes early");
        second.GetProperty("totalPages").GetInt32().Should().Be(3);
    }

    private HttpClient Owner => CreateGymOwnerClient(gymId: _gymId);

    private string Announcements => $"api/v1/gyms/{_gymId}/announcements";

    private async Task PostAsync(string title, bool isDraft)
    {
        var created = await Owner.PostAsJsonAsync(
            Announcements, new { title, content = "Details at the desk", category = "General", targetAudience = "All", isDraft });
        created.EnsureSuccessStatusCode();
    }

    private async Task<List<string?>> TitlesSeenByAsync(HttpClient client)
    {
        var page = await PtTestGym.DataAsync(client, $"{Announcements}?page=1&pageSize=20");
        page.GetProperty("totalCount").GetInt32().Should().Be(page.GetProperty("items").GetArrayLength());
        return page.GetProperty("items").EnumerateArray().Select(a => a.GetProperty("title").GetString()).ToList();
    }
}
