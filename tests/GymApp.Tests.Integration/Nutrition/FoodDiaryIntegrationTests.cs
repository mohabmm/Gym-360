using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Tests.Integration.Abstractions;

namespace GymApp.Tests.Integration.Nutrition;

/// <summary>What the member writes down in a day, food and water, over the addresses the apps use.</summary>
public sealed class FoodDiaryIntegrationTests : DietIntegrationTest
{
    private const string FoodLog = $"{Nutrition}/food-log";
    private const string WaterLog = $"{Nutrition}/water-log";
    private static readonly DateOnly Day = new(2026, 12, 20);

    public FoodDiaryIntegrationTests(IntegrationTestWebAppFactory factory) : base(factory) { }

    private static object Food(string name, int calories) => new { name, quantity = 100, unit = "g", calories, protein = 10, carbs = 20, fat = 4 };

    private async Task EatAsync(HttpClient member, DateOnly day, params object[] foods)
    {
        var answer = await member.PostAsJsonAsync(FoodLog, new { gymId = GymId, date = day, mealType = "breakfast", foodItems = foods });
        answer.StatusCode.Should().Be(HttpStatusCode.Created, await answer.Content.ReadAsStringAsync());
    }

    private Task<JsonElement> SeeAsync(HttpClient who, string log, DateOnly day) => ReadAsync(who, $"{log}?gymId={GymId}&date={day:yyyy-MM-dd}");

    private static async Task<JsonElement> ReadAsync(HttpClient who, string address) => await DataOfAsync(await who.GetAsync(address));

    private static IEnumerable<string?> NamesIn(JsonElement day) =>
        day.GetProperty("meals").EnumerateArray().SelectMany(m => m.GetProperty("foodItems").EnumerateArray()).Select(f => f.GetProperty("name").GetString());

    private static decimal Number(JsonElement data, string name) => data.GetProperty(name).GetDecimal();

    [Fact]
    public async Task Food_written_down_shows_in_the_day_to_the_member_and_their_coach_until_it_is_taken_out()
    {
        var (coach, member) = await StartAsync();
        await EatAsync(member, Day, Food("فول", 150), Food("بيض", 210));
        var coachsView = $"{Nutrition}/clients/{TraineeId}/food-log";

        var day = await SeeAsync(member, FoodLog, Day);
        NamesIn(day).Should().Equal("فول", "بيض");
        NamesIn(await SeeAsync(coach, coachsView, Day)).Should().Equal("فول", "بيض");
        NamesIn(await SeeAsync(member, FoodLog, Day.AddDays(1))).Should().BeEmpty();

        var stranger = WithGym(CreateTrainerClient(Guid.NewGuid(), GymId));
        (await stranger.GetAsync($"{coachsView}?gymId={GymId}&date={Day:yyyy-MM-dd}")).IsSuccessStatusCode.Should().BeFalse("only their own coach reads what they eat");

        var first = $"{FoodLog}/meals/{day.GetProperty("meals")[0].GetProperty("id").GetGuid()}/items/0";
        (await WithGym(CreateTraineeClient(Guid.NewGuid(), GymId)).DeleteAsync(first)).IsSuccessStatusCode.Should().BeFalse("it is not theirs");
        (await member.DeleteAsync(first)).StatusCode.Should().Be(HttpStatusCode.NoContent);

        day = await SeeAsync(member, FoodLog, Day);
        NamesIn(day).Should().Equal("بيض");
        Number(day, "totalCalories").Should().Be(210);
    }

    [Fact]
    public async Task The_summary_is_the_average_of_the_days_written_down()
    {
        var (_, member) = await StartAsync();
        await EatAsync(member, Day, Food("رز", 300), Food("فراخ", 300));
        await EatAsync(member, Day.AddDays(-2), Food("مكرونة", 200));
        await EatAsync(member, Day.AddDays(-9), Food("بيتزا", 900));

        var week = await ReadAsync(member, $"{FoodLog}/summary?gymId={GymId}&from={Day.AddDays(-6):yyyy-MM-dd}&to={Day:yyyy-MM-dd}");
        var empty = await ReadAsync(member, $"{FoodLog}/summary?gymId={GymId}&from={Day.AddDays(1):yyyy-MM-dd}&to={Day.AddDays(3):yyyy-MM-dd}");

        string[] averages = ["totalDays", "averageCalories", "averageProtein", "averageCarbs", "averageFat"];
        averages.Select(name => Number(week, name)).Should().Equal(2, 400, 15, 30, 6);
        averages.Select(name => Number(empty, name)).Should().Equal(0, 0, 0, 0, 0);
    }

    [Fact]
    public async Task Glasses_show_in_the_order_they_were_drunk_against_the_members_goal()
    {
        var (_, member) = await StartAsync();
        int[] glasses = [150, 250, 350, 500, 100, 200];
        foreach (var amountMl in glasses)
            (await member.PostAsJsonAsync(WaterLog, new { gymId = GymId, date = Day, amountMl })).StatusCode.Should().Be(HttpStatusCode.Created);
        (await member.PutAsJsonAsync($"{WaterLog}/target", new { gymId = GymId, date = Day, targetMl = 3000 })).StatusCode.Should().Be(HttpStatusCode.NoContent);

        var day = await SeeAsync(member, WaterLog, Day);

        day.GetProperty("entries").EnumerateArray().Select(e => e.GetProperty("amountMl").GetInt32()).Should().Equal(glasses);
        Number(day, "totalMl").Should().Be(glasses.Sum());
        Number(day, "targetMl").Should().Be(3000);
        Number(await SeeAsync(member, WaterLog, Day.AddDays(1)), "totalMl").Should().Be(0);
    }

    // A glass pressed by mistake stayed in the day for good.
    [Fact]
    public async Task A_glass_pressed_by_mistake_is_taken_back_and_only_by_the_member()
    {
        var (_, member) = await StartAsync();
        foreach (var amountMl in new[] { 250, 500, 150 })
            await member.PostAsJsonAsync(WaterLog, new { gymId = GymId, date = Day, amountMl });
        var mistake = (await SeeAsync(member, WaterLog, Day)).GetProperty("entries").EnumerateArray().Single(e => e.GetProperty("amountMl").GetInt32() == 500);
        var glass = $"{WaterLog}/entries/{mistake.GetProperty("id").GetGuid()}";

        (await WithGym(CreateTraineeClient(Guid.NewGuid(), GymId)).DeleteAsync(glass)).StatusCode.Should().Be(HttpStatusCode.NotFound, "it is not theirs");
        (await member.DeleteAsync(glass)).StatusCode.Should().Be(HttpStatusCode.NoContent);
        (await member.DeleteAsync(glass)).StatusCode.Should().Be(HttpStatusCode.NotFound, "it is gone already");

        var day = await SeeAsync(member, WaterLog, Day);
        Number(day, "totalMl").Should().Be(400);
        day.GetProperty("entries").EnumerateArray().Select(e => e.GetProperty("amountMl").GetInt32()).Should().Equal(250, 150);
    }

    [Theory]
    [InlineData(0)]
    [InlineData(-250)]
    public async Task Water_that_is_not_an_amount_is_refused(int amountMl)
    {
        var (_, member) = await StartAsync();

        (await member.PostAsJsonAsync(WaterLog, new { gymId = GymId, date = Day, amountMl })).StatusCode.Should().Be(HttpStatusCode.BadRequest);
        (await member.PutAsJsonAsync($"{WaterLog}/target", new { gymId = GymId, date = Day, targetMl = amountMl })).StatusCode.Should().Be(HttpStatusCode.BadRequest);
    }

    [Fact]
    public async Task Water_for_another_gym_is_refused()
    {
        var (_, member) = await StartAsync();

        var answer = await member.PostAsJsonAsync(WaterLog, new { gymId = Guid.NewGuid(), date = Day, amountMl = 250 });

        answer.IsSuccessStatusCode.Should().BeFalse();
        Number(await SeeAsync(member, WaterLog, Day), "totalMl").Should().Be(0);
    }

    [Fact]
    public async Task The_food_list_is_searched_in_arabic_and_comes_in_pages()
    {
        var (_, member) = await StartAsync();
        Task<JsonElement> FindAsync(string query) => ReadAsync(member, $"{Nutrition}/food-database?{query}");
        static List<string?> Ids(JsonElement page) => page.GetProperty("items").EnumerateArray().Select(f => f.GetProperty("id").GetString()).ToList();

        var all = await FindAsync("pageSize=500");
        var total = Ids(all).Count;
        var second = await FindAsync("page=2&pageSize=3");
        var rice = await FindAsync("query=" + Uri.EscapeDataString("رز"));

        total.Should().BeGreaterThan(6);
        Ids(second).Should().Equal(Ids(all).Skip(3).Take(3));
        (Number(second, "totalCount"), Number(second, "totalPages")).Should().Be((total, Math.Ceiling(total / 3m)));
        rice.GetProperty("items").EnumerateArray().Select(f => f.GetProperty("nameArabic").GetString()).Should().NotBeEmpty().And.OnlyContain(name => name!.Contains("رز"));
    }
}
