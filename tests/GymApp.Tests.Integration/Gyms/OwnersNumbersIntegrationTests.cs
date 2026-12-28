using GymApp.Common.Application.Time;
using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Modules.Gyms.Domain.Enums;
using GymApp.Modules.Gyms.Domain.ValueObjects;
using GymApp.Tests.Integration.Abstractions;

namespace GymApp.Tests.Integration.Gyms;

/// <summary>What an owner's dashboard counts: this gym's own people, visits and classes, never the gym's next door.</summary>
public sealed class OwnersNumbersIntegrationTests : BaseIntegrationTest
{
    public OwnersNumbersIntegrationTests(IntegrationTestWebAppFactory factory)
        : base(factory) { }

    /// <summary>A gym with this many members, all of whom came today; the first joined <paramref name="monthsAgo"/> months ago.</summary>
    private async Task<Gym> GymWithAsync(int members, int monthsAgo = 0)
    {
        var people = Enumerable.Range(1, members).Select(_ => Guid.NewGuid()).ToList();
        var gym = await GymSeed.ActiveGymAsync(Factory.Services, g => people.ForEach(id => g.AddMember(new MemberId(id))));
        var cards = people.Select((id, i) => GymMember.Create(gym.Id, id, $"M-{i + 1:0000}", null)).ToList();
        if (monthsAgo > 0)
            cards[0].JoinedOn(GymCalendar.LastMonths(monthsAgo + 1, DateTime.UtcNow)[0].StartUtc.AddDays(9));
        await GymSeed.SaveAsync(Factory.Services,
            [.. cards, .. people.Select(id => CheckIn.Create(gym.Id, id, CheckInMethod.Manual))]);
        return gym;
    }

    private static GymClass ClassAt(Guid gymId, string name) => GymClass.Create(gymId, Guid.NewGuid(), new GymClassDetails
    {
        Name = name,
        Schedule = new ClassSchedule(DayOfWeek.Monday, new TimeOnly(8, 0), 60, IsRecurring: true),
        Capacity = 1,
        WaitlistEnabled = true
    });

    /// <summary>A class of one place: one person is in, the other waits.</summary>
    private Task FullClassAsync(Guid gymId, string name)
    {
        var gymClass = ClassAt(gymId, name);
        gymClass.Book(Guid.NewGuid());
        gymClass.Book(Guid.NewGuid());
        return GymSeed.SaveAsync(Factory.Services, gymClass);
    }

    private Task CancelledClassAsync(Guid gymId, string name)
    {
        var gymClass = ClassAt(gymId, name);
        gymClass.Cancel();
        return GymSeed.SaveAsync(Factory.Services, gymClass);
    }

    [Fact]
    public async Task The_dashboard_counts_this_gym_and_not_the_one_next_door()
    {
        var gym = await GymWithAsync(members: 3, monthsAgo: 2);
        var nextDoor = await GymWithAsync(members: 5);
        await FullClassAsync(gym.Id, "Yoga");
        await CancelledClassAsync(gym.Id, "Pilates");
        await FullClassAsync(nextDoor.Id, "Boxing");
        await FullClassAsync(nextDoor.Id, "Spin");

        var numbers = await CreateGymOwnerClient(gymId: gym.Id).GetDataAsync($"api/v1/gyms/{gym.Id}/analytics");
        int Count(string name) => numbers.GetProperty(name).GetInt32();

        Count("totalMembers").Should().Be(3);
        Count("checkInsToday").Should().Be(3);
        Count("checkInsThisMonth").Should().Be(3);
        Count("totalClasses").Should().Be(1, "the class list does not show the cancelled one either");
        Count("activeBookings").Should().Be(1, "the second one is only waiting for a place");
        var growth = numbers.GetProperty("memberGrowth");
        growth.Column<int>("active").Should().Equal(0, 0, 0, 1, 1, 3);
        growth.Column<int>("new").Should().Equal(0, 0, 0, 1, 0, 2);
    }

    [Fact]
    public async Task The_class_list_has_this_gyms_classes_without_the_cancelled_ones()
    {
        var (gym, nextDoor) = (await GymWithAsync(members: 1), await GymWithAsync(members: 1));
        await FullClassAsync(gym.Id, "Yoga");
        await FullClassAsync(nextDoor.Id, "Boxing");
        await CancelledClassAsync(gym.Id, "Spin");

        var classes = await CreateGymOwnerClient(gymId: gym.Id).GetDataAsync($"api/v1/gyms/{gym.Id}/classes");

        classes.Column<string>("name").Should().Equal("Yoga");
    }

    [Fact]
    public async Task The_member_list_says_how_many_pages_there_are()
    {
        var gym = await GymWithAsync(members: 5);
        var owner = CreateGymOwnerClient(gymId: gym.Id);

        async Task<(int Rows, int Count, int Pages)> PageAsync(int page)
        {
            var list = await owner.GetDataAsync($"api/v1/gyms/{gym.Id}/members?page={page}&pageSize=2");
            return (list.GetProperty("items").GetArrayLength(), list.GetProperty("totalCount").GetInt32(), list.GetProperty("totalPages").GetInt32());
        }

        (await PageAsync(1)).Should().Be((2, 5, 3));
        (await PageAsync(3)).Should().Be((1, 5, 3));
    }
}
