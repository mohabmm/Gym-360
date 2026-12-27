using System.Text.Json;
using GymApp.Common.Application.Abstractions;
using GymApp.Modules.Communication.Domain.Entities;
using GymApp.Modules.Communication.Domain.Enums;
using GymApp.Modules.Communication.Infrastructure.Data;
using GymApp.Modules.Training.Domain.Entities;
using GymApp.Modules.Training.Domain.Repositories;
using GymApp.Modules.Training.Domain.ValueObjects;
using GymApp.Modules.Training.Infrastructure.Data;
using GymApp.Tests.Integration.Abstractions;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.Training;

/// <summary>"Download my data": everything a module keeps about the person, and nothing about anyone else.</summary>
public sealed class MyDataIntegrationTests : BaseIntegrationTest
{
    private readonly Guid _gym = Guid.NewGuid();
    private readonly Guid _member = Guid.NewGuid();
    private readonly Guid _someoneElse = Guid.NewGuid();

    public MyDataIntegrationTests(IntegrationTestWebAppFactory factory) : base(factory) { }

    private async Task<JsonElement> ExportAsync(string module)
    {
        var provider = Scope.ServiceProvider.GetServices<IUserDataProvider>().Single(p => p.ModuleName == module);
        return JsonSerializer.SerializeToElement(await provider.GetUserDataAsync(_member));
    }

    private ChallengeAward Award(Guid trainee, string reward) => ChallengeAward.Reach(new ChallengeReach
    {
        GymId = _gym, TraineeId = trainee, Window = new ChallengeWindow { Start = new DateOnly(2026, 12, 1), End = new DateOnly(2026, 12, 30) },
        Target = 8, Count = 8, RewardTextAr = reward, RewardTextEn = reward,
    });

    [Fact]
    public async Task The_training_file_holds_the_persons_own_reward_only()
    {
        var db = GetService<TrainingDbContext>();
        db.ChallengeAwards.AddRange(Award(_member, "InBody scan"), Award(_someoneElse, "Free T-shirt"));
        await db.SaveChangesAsync();

        (await ExportAsync("Training")).GetProperty("FirstMonthChallengeAwards").Column<string>("RewardTextEn").Should().Equal("InBody scan");
    }

    // The desk's phone and the coach's reach the target together: one reward, and the second try leaves nothing behind.
    [Fact]
    public async Task A_member_is_rewarded_once_however_many_times_the_target_is_reached()
    {
        var awards = GetService<IChallengeAwardRepository>();

        (await awards.TryAddAsync(Award(_member, "InBody scan"))).Should().BeTrue();
        (await awards.TryAddAsync(Award(_member, "InBody scan"))).Should().BeFalse();

        await GetService<TrainingDbContext>().SaveChangesAsync();
        (await awards.ListAsync(_gym, delivered: null)).Should().ContainSingle();
    }

    private NotificationPreference SilencedIn(Guid gym, Guid person)
    {
        var choice = NotificationPreference.Create(person, gym);
        choice.SetPreference(NotificationType.Announcement, pushEnabled: false, inAppEnabled: true);
        return choice;
    }

    // The apps save the switches under the gym, and the file looked for ones under no gym: it was always empty.
    [Fact]
    public async Task The_communication_file_holds_the_switches_the_person_set()
    {
        var db = GetService<CommunicationDbContext>();
        db.NotificationPreferences.AddRange(SilencedIn(_gym, _member), SilencedIn(_gym, _someoneElse));
        await db.SaveChangesAsync();

        var choices = (await ExportAsync("Communication")).GetProperty("NotificationPreferences");

        choices.Column<Guid>("UserId").Should().Equal(_member);
        choices.Column<Guid>("GymId").Should().Equal(_gym);
    }
}
