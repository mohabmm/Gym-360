using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using GymApp.Modules.Gyms.Domain.ValueObjects;
using GymApp.Modules.Gyms.Infrastructure.Data;
using GymApp.Modules.Identity.Application.Abstractions;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Tests.Integration.Abstractions;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.Pt;

/// <summary>A coach puts a picture and a word about themselves, and the client opens their page.</summary>
public sealed class CoachPageTests : BaseIntegrationTest
{
    private static readonly byte[] Picture = [0xFF, 0xD8, 0xFF, 0xE0, 0, 4, 1, 2, 0xFF, 0xD9];

    private readonly Guid _memberId = Guid.NewGuid();

    public CoachPageTests(IntegrationTestWebAppFactory factory)
        : base(factory) { }

    [Fact]
    public async Task The_client_sees_the_coachs_picture_words_and_specialities()
    {
        var gymId = await PtTestGym.RegisterAsync(Factory.Services, _memberId);
        var coachId = await CoachInAsync(gymId);
        var coach = CreateTrainerClient(coachId, gymId);

        (await coach.PutAsJsonAsync($"api/v1/gyms/{gymId}/trainers/me/profile",
            new { bio = "10 سنين تدريب", specializations = new[] { "نزول وزن", "تأهيل" } })).EnsureSuccessStatusCode();
        var first = await SetPictureAsync(coach);
        var second = await SetPictureAsync(coach);

        var page = await PtTestGym.DataAsync(CreateTraineeClient(_memberId, gymId), $"api/v1/gyms/{gymId}/trainers/{coachId}");
        page.GetProperty("bio").GetString().Should().Be("10 سنين تدريب");
        page.GetProperty("specializations").EnumerateArray().Select(s => s.GetString()).Should().Equal("نزول وزن", "تأهيل");
        page.GetProperty("profilePhotoUrl").GetString().Should().Be(second);
        (await HttpClient.GetAsync(second)).Content.Headers.ContentType!.MediaType.Should().Be("image/jpeg");
        (await HttpClient.GetAsync(first)).StatusCode.Should().Be(HttpStatusCode.NotFound, "the picture before was replaced");

        await EraseAsync(coachId);
        (await HttpClient.GetAsync(second)).StatusCode.Should().Be(HttpStatusCode.NotFound, "the person was erased");
    }

    [Fact]
    public async Task Someone_who_is_no_coach_of_the_gym_has_no_page_to_write_on()
    {
        var gymId = await PtTestGym.RegisterAsync(Factory.Services, _memberId);

        var written = await CreateTraineeClient(_memberId, gymId)
            .PutAsJsonAsync($"api/v1/gyms/{gymId}/trainers/me/profile", new { bio = "أنا" });

        written.StatusCode.Should().Be(HttpStatusCode.NotFound);
    }

    private async Task<Guid> CoachInAsync(Guid gymId)
    {
        var coach = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainer);
        using var scope = Factory.Services.CreateScope();
        var gyms = scope.ServiceProvider.GetRequiredService<GymsDbContext>();
        (await gyms.Gyms.SingleAsync(g => g.Id == gymId)).AddTrainer(new TrainerId(coach.Id));
        await gyms.SaveChangesAsync();
        return coach.Id;
    }

    private async Task EraseAsync(Guid userId)
    {
        using var scope = Factory.Services.CreateScope();
        await scope.ServiceProvider.GetRequiredService<IUserDataPurger>().PurgeAsync(userId);
    }

    private static async Task<string> SetPictureAsync(HttpClient coach)
    {
        var file = new ByteArrayContent(Picture);
        file.Headers.ContentType = new MediaTypeHeaderValue("image/jpeg");
        var answer = await coach.PostAsync("api/v1/identity/profile/photo", new MultipartFormDataContent { { file, "file", "me.jpg" } });
        answer.StatusCode.Should().Be(HttpStatusCode.OK, await answer.Content.ReadAsStringAsync());
        return (await PtTestGym.DataOf(answer)).GetProperty("photoUrl").GetString()!;
    }
}
