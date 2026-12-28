using System.Net.Http.Json;
using GymApp.Common.Application.Abstractions;
using GymApp.Common.Application.Tenancy;
using GymApp.Modules.Communication.Domain.Enums;
using GymApp.Modules.Communication.Domain.Entities;
using GymApp.Modules.Communication.Infrastructure.Data;
using GymApp.Tests.Integration.Abstractions;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.HardTenancy;

/// <summary>The platform tells a person "your account is deleted". It must be true, and true for them only.</summary>
public sealed class NothingLeftOfADeletedPersonTests : HardTenancyTest
{
    // What a coach made for the gym stays the gym's; members keep the plan they were given.
    private static readonly string[] StaysWithTheGym =
    [
        "classes.TrainerId",
        "programs.TrainerId",
        "workouts.TrainerId",
        "plan_templates.OwnerTrainerId",
        "training_plans.TrainerId",
        "challenge_awards.TrainerId",
    ];

    private static readonly string[] Modules = ["Gyms", "Training", "Communication", "Gamification"];

    public NothingLeftOfADeletedPersonTests(HardTenancyWebAppFactory factory) : base(factory) { }

    private async Task EraseAsync(GymRegistration gym, Guid person)
    {
        using var scope = Factory.ScopeFor(gym);
        foreach (var eraser in scope.ServiceProvider.GetServices<IUserDataEraser>().Where(e => Modules.Contains(e.ModuleName)))
            await eraser.EraseAsync(person);
    }

    [Fact]
    public async Task No_table_of_the_gym_names_them_any_more_and_everybody_elses_rows_are_all_there()
    {
        var (gym, person, somebodyElse) = (await OpenGymAsync(), Guid.NewGuid(), Guid.NewGuid());
        var rows = new PersonRows(Factory.ConnectionString);
        var places = await rows.FindAsync(Modules.Select(m => $"{gym.SchemaPrefix}_{m.ToLowerInvariant()}").ToArray());
        foreach (var place in places)
        {
            await rows.PutAsync(place, person);
            await rows.PutAsync(place, somebodyElse);
        }

        await EraseAsync(gym, person);

        (await rows.NamingAsync(places, person)).Should().BeEquivalentTo(StaysWithTheGym);
        (await rows.NamingAsync(places, somebodyElse)).Should().BeEquivalentTo(places.Select(p => p.Name));
    }

    private async Task<Guid> AddAsync(GymRegistration gym, string kind) =>
        (await DataAsync(await StaffClient(gym).PostAsJsonAsync($"api/v1/identity/users/{kind}", new
        {
            firstName = "Sara", lastName = "Adel", phone = AccountSeed.NewPhone(), email = $"p-{Guid.NewGuid():N}@test.local",
        }))).GetProperty("userId").GetGuid();

    private async Task<(int Members, int Coaches, List<Guid> Roster)> PeopleOfAsync(GymRegistration gym)
    {
        var page = await GetDataAsync(StaffClient(gym), $"api/v1/gyms/{gym.GymId}");
        var roster = await GetDataAsync(StaffClient(gym), $"api/v1/gyms/{gym.GymId}/members?page=1&pageSize=50");
        return (page.GetProperty("memberCount").GetInt32(), page.GetProperty("trainerCount").GetInt32(),
            roster.GetProperty("items").Column<Guid>("memberId"));
    }

    // They stayed on the gym's own list: a row with no name that still took a paid place in the plan.
    [Fact]
    public async Task A_deleted_member_or_coach_leaves_the_gyms_list_and_frees_their_place()
    {
        var gym = await OpenGymAsync();
        var (member, stays, coach) = (await AddAsync(gym, "staff-create"), await AddAsync(gym, "staff-create"), await AddAsync(gym, "staff-create-trainer"));
        await RunJobAsync("ProcessOutboxMessagesJob");
        (await StaffClient(gym).PostAsJsonAsync($"api/v1/gyms/{gym.GymId}/trainers", new { trainerId = coach })).EnsureSuccessStatusCode();
        (await PeopleOfAsync(gym)).Should().BeEquivalentTo((2, 1, new[] { member, stays }));

        foreach (var person in new[] { member, coach })
            (await AdminClient().DeleteAsync($"api/v1/admin/users/{person}")).EnsureSuccessStatusCode();

        (await PeopleOfAsync(gym)).Should().BeEquivalentTo((1, 0, new[] { stays }));
    }

    [Fact]
    public async Task Their_chats_go_and_other_peoples_chats_stay()
    {
        var (gym, person, coach) = (await OpenGymAsync(), Guid.NewGuid(), Guid.NewGuid());
        var theirs = Conversation.Create(gym.GymId, ConversationType.Direct, [coach, person]);
        var others = Conversation.Create(gym.GymId, ConversationType.Direct, [coach, Guid.NewGuid()]);
        using var scope = Factory.ScopeFor(gym);
        var chats = scope.ServiceProvider.GetRequiredService<CommunicationDbContext>();
        chats.AddRange(theirs, others);
        await chats.SaveChangesAsync();

        await EraseAsync(gym, person);

        chats.ChangeTracker.Clear();
        chats.Conversations.Select(c => c.Id).Should().Equal(others.Id);
    }
}
