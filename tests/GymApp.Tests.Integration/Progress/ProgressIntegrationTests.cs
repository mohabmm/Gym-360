using System.Net;
using System.Net.Http.Json;
using GymApp.Modules.Progress.Domain.Entities;
using GymApp.Modules.Progress.Domain.Enums;
using GymApp.Modules.Progress.Domain.ValueObjects;
using GymApp.Modules.Progress.Infrastructure.Persistence;
using GymApp.Tests.Integration.Abstractions;

namespace GymApp.Tests.Integration.Progress;

public sealed class ProgressIntegrationTests : BaseIntegrationTest
{
    public ProgressIntegrationTests(IntegrationTestWebAppFactory factory)
        : base(factory) { }

    #region Body Metrics

    [Fact]
    public async Task LogBodyMetric_Unauthenticated_ReturnsUnauthorized()
    {
        // Act
        var response = await HttpClient.PostAsJsonAsync("api/v1/progress/body-metrics", new
        {
            UserId = Guid.NewGuid(),
            GymId = Guid.NewGuid(),
            Date = "2026-01-01",
            WeightKg = 80.0
        });

        // Assert
        response.StatusCode.Should().Be(HttpStatusCode.Unauthorized);
    }

    #endregion

    #region Progress Photos

    [Fact]
    public async Task A_member_scrolls_through_all_their_photos_newest_first_and_sees_nobody_elses()
    {
        var (gym, member, day) = (Guid.NewGuid(), Guid.NewGuid(), new DateOnly(2026, 11, 10));
        ProgressPhoto Photo(Guid person, int daysAgo) => ProgressPhoto.Create(
            person, gym, new ProgressPhotoDetails { PhotoUrl = "p", ThumbnailUrl = "p", Angle = PhotoAngle.Front, Date = day.AddDays(-daysAgo) }).Value;
        var progress = GetService<ProgressDbContext>();
        progress.AddRange(Photo(member, 7), Photo(member, 0), Photo(member, 30), Photo(Guid.NewGuid(), 1));
        await progress.SaveChangesAsync();
        async Task<(List<string> Dates, int Page, int Total, int Pages)> PageAsync(int page, int size)
        {
            var answer = await CreateTraineeClient(member).GetDataAsync($"api/v1/progress/photos?gymId={gym}&page={page}&pageSize={size}");
            return (answer.GetProperty("items").Column<string>("date"), answer.GetProperty("page").GetInt32(),
                answer.GetProperty("totalCount").GetInt32(), answer.GetProperty("totalPages").GetInt32());
        }

        (await PageAsync(1, 2)).Should().BeEquivalentTo((new List<string> { "2026-11-10", "2026-11-03" }, 1, 3, 2), o => o.WithStrictOrdering());
        (await PageAsync(2, 2)).Should().BeEquivalentTo((new List<string> { "2026-10-11" }, 2, 3, 2), o => o.WithStrictOrdering());
        (await PageAsync(0, 0)).Should().BeEquivalentTo((new List<string> { "2026-11-10", "2026-11-03", "2026-10-11" }, 1, 3, 1), o => o.WithStrictOrdering());
    }

    [Fact]
    public async Task GetProgressPhotos_Unauthenticated_ReturnsUnauthorized()
    {
        // Act
        var response = await HttpClient.GetAsync(
            $"api/v1/progress/photos?userId={Guid.NewGuid()}&gymId={Guid.NewGuid()}");

        // Assert
        response.StatusCode.Should().Be(HttpStatusCode.Unauthorized);
    }

    #endregion
}
