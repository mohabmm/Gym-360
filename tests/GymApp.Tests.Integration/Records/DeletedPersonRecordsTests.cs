using System.Net;
using GymApp.Common.Application.Media;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.ValueObjects;
using GymApp.Modules.Identity.Infrastructure.Persistence;
using GymApp.Modules.Nutrition.Domain.Entities;
using GymApp.Modules.Nutrition.Domain.ValueObjects;
using GymApp.Modules.Nutrition.Infrastructure.Persistence;
using GymApp.Modules.Progress.Domain.Entities;
using GymApp.Modules.Progress.Domain.Enums;
using GymApp.Modules.Progress.Domain.ValueObjects;
using GymApp.Modules.Progress.Infrastructure.Persistence;
using GymApp.Tests.Integration.Abstractions;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.Records;

/// <summary>
/// The admin deletes one person for good. Everything the app knew about them goes, and nothing of
/// anybody else's: a slip here would empty every other member's food diary, weights and photos.
/// </summary>
public sealed class DeletedPersonRecordsTests : RecordsTest
{
    private static readonly byte[] Jpeg = [0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46, 0x49, 0x46, 0x00, 0x01, 0x01, 0x00, 0x00, 0x01, 0xFF, 0xD9];

    public DeletedPersonRecordsTests(IntegrationTestWebAppFactory factory) : base(factory) { }

    private IMediaStorage Files => GetService<IMediaStorage>();

    private async Task PutAsync<TContext>(params object[] records) where TContext : DbContext
    {
        using var scope = Factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<TContext>();
        db.AddRange(records);
        await db.SaveChangesAsync();
    }

    /// <summary>What we hold about someone who opened an account, owns a gym company and helps in our team.</summary>
    private async Task<Guid> PutAccountRecordsAsync(Guid person)
    {
        var owner = Owner.Create(person, "Fit Co", "bills@test.local");
        await PutAsync<IdentityDbContext>(
            OtpCode.Create(person, "123456", OtpPurpose.PasswordReset, TimeSpan.FromMinutes(5)),
            UserConsent.Create(person, "Marketing", "yes", "10.0.0.1"),
            PlatformAdmin.Create(person, AdminRole.Support, createdBy: null),
            owner,
            Contract.Create(owner.Id, new ContractDetails { DashboardMode = DashboardMode.Both, PlanTier = "Pro", EffectiveFrom = Noon }));
        return owner.Id;
    }

    private Task PutFoodRecordsAsync(Guid person)
    {
        var diet = MealPlan.Create(Coach, Gym, new MealPlanDetails { Name = "Diet", DailyCalorieTarget = 2000, MacroTargets = new MacroTargets(150, 200, 60) }, isTemplate: false);
        diet.AssignToClient(person);
        return PutAsync<NutritionDbContext>(FoodLog.Create(person, Gym, Day), WaterLog.Create(person, Gym, Day), diet);
    }

    /// <summary>Weights, goal, streak, a story and a photo; answers where the photo's file is kept.</summary>
    private async Task<string> PutBodyRecordsAsync(Guid person)
    {
        using var picture = new MemoryStream(Jpeg);
        var file = (await Files.SaveAsync(new MediaUpload(Gym, "progress-photos", picture))).Value.Key;
        var photo = ProgressPhoto.Create(person, Gym, new ProgressPhotoDetails { PhotoUrl = "p", ThumbnailUrl = "p", Angle = PhotoAngle.Front, Date = Day }).Value;
        photo.AttachFile(file);
        await PutAsync<ProgressDbContext>(
            photo,
            Streak.Create(person, Gym, StreakType.DailyWorkout).Value,
            ProgressGoal.Create(person, Gym, new ProgressGoalChoice(ProgressGoalType.LoseFat, 70m, person)).Value,
            BodyMetricEntry.Create(new BodyMetricEntryDetails
            {
                UserId = person, GymId = Gym, Date = Day, Source = MetricSource.SelfReported, LoggedBy = person,
                Reading = new BodyMetricReading { Weight = 80m, WeightUnit = WeightUnit.Kg },
            }).Value,
            SuccessStory.Submit(new SuccessStorySubmission
            {
                UserId = person, GymId = Gym, ConsentText = "yes", NowUtc = Noon,
                Before = new StoryPhoto(Another, person, Day.AddDays(-60), true),
                After = new StoryPhoto(photo.Id, person, Day, true),
            }).Value);
        return file;
    }

    private sealed record Known(Guid Id, Guid Company, string PhotoFile);

    private async Task<Dictionary<string, int>> RecordsOfAsync(Known known)
    {
        var person = known.Id;
        using var scope = Factory.Services.CreateScope();
        var (account, food, body) = (scope.ServiceProvider.GetRequiredService<IdentityDbContext>(),
            scope.ServiceProvider.GetRequiredService<NutritionDbContext>(), scope.ServiceProvider.GetRequiredService<ProgressDbContext>());
        return new Dictionary<string, int>
        {
            ["account"] = await account.Users.CountAsync(row => row.Id == person),
            ["codes"] = await account.OtpCodes.CountAsync(row => row.UserId == person),
            ["consents"] = await account.UserConsents.CountAsync(row => row.UserId == person),
            ["our team"] = await account.PlatformAdmins.CountAsync(row => row.UserId == person),
            ["company"] = await account.Owners.CountAsync(row => row.UserId == person),
            ["contract"] = await account.Contracts.CountAsync(row => row.OwnerId == known.Company),
            ["food"] = await food.FoodLogs.CountAsync(row => row.UserId == person),
            ["water"] = await food.WaterLogs.CountAsync(row => row.UserId == person),
            ["diet"] = await food.MealPlans.CountAsync(row => row.ClientId == person),
            ["weights"] = await body.BodyMetricEntries.CountAsync(row => row.UserId == person),
            ["photos"] = await body.ProgressPhotos.CountAsync(row => row.UserId == person),
            ["streaks"] = await body.Streaks.CountAsync(row => row.UserId == person),
            ["goal"] = await body.ProgressGoals.CountAsync(row => row.UserId == person),
            ["stories"] = await body.SuccessStories.CountAsync(row => row.UserId == person),
        };
    }

    private async Task<Known> SomeoneWeKnowWellAsync()
    {
        var person = (await AccountSeed.CreateAsync(Factory.Services, UserRole.GymOwner)).Id;
        await PutFoodRecordsAsync(person);
        return new Known(person, await PutAccountRecordsAsync(person), await PutBodyRecordsAsync(person));
    }

    [Fact]
    public async Task A_deleted_person_leaves_nothing_behind_and_nobody_else_loses_anything()
    {
        var (gone, stays) = (await SomeoneWeKnowWellAsync(), await SomeoneWeKnowWellAsync());

        await CreateAdminClient().DeleteAsync($"api/v1/admin/users/{gone.Id}").ShouldBeAsync(HttpStatusCode.NoContent);

        (await RecordsOfAsync(gone)).Should().AllSatisfy(kept => kept.Value.Should().Be(0, kept.Key));
        (await RecordsOfAsync(stays)).Should().AllSatisfy(kept => kept.Value.Should().Be(1, kept.Key));
        (await Files.OpenAsync(gone.PhotoFile)).Should().BeNull("a photo of their body is not kept");
        await using var other = (await Files.OpenAsync(stays.PhotoFile))!.Content;
        other.Length.Should().Be(Jpeg.Length);
    }
}
