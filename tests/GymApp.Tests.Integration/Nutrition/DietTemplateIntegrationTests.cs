using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Common.Application.Abstractions;
using GymApp.Tests.Integration.Abstractions;
using GymApp.Tests.Integration.Pt;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.Nutrition;

/// <summary>
/// A coach keeps a diet template, gives it to a client in their size and changes or deletes it
/// later; the client sees the plan right away and keeps it. Nobody else reaches the template.
/// </summary>
public sealed class DietTemplateIntegrationTests : DietIntegrationTest
{
    private const string Templates = $"{Nutrition}/diet-templates";

    public DietTemplateIntegrationTests(IntegrationTestWebAppFactory factory) : base(factory) { }

    [Fact]
    public async Task Coach_makes_a_template_gives_it_and_the_client_keeps_their_plan_whatever_happens_to_it()
    {
        var (coach, trainee) = await StartAsync();
        var id = await CreateAsync(coach);
        var listed = (await PtTestGym.DataAsync(coach, Templates)).EnumerateArray().Single();
        listed.GetProperty("name").GetString().Should().Be("تنشيف الكابتن");
        listed.GetProperty("sizes").GetProperty("min").GetInt32().Should().Be(1200);
        (await ClientAsync(coach)).GetProperty("planName").ValueKind.Should().Be(JsonValueKind.Null);

        var shared = await DataOfAsync(await ShareAsync(coach, id, calories: 1500));

        shared.GetProperty("clients").GetInt32().Should().Be(1);
        var today = await PtTestGym.DataAsync(trainee, Today);
        (today.GetProperty("planName").GetString(), today.GetProperty("targetCalories").GetDecimal()).Should().Be(("تنشيف الكابتن", 1500));
        RiceOf(today).Should().Be(230, "300 g is for 2000 kcal");
        (await ClientAsync(coach)).GetProperty("planName").GetString().Should().Be("تنشيف الكابتن");

        await DataOfAsync(await coach.PutAsJsonAsync($"{Templates}/{id}", Written("قالب تاني", grams: 100)));
        var changed = await PtTestGym.DataAsync(coach, $"{Templates}/{id}");
        changed.GetProperty("name").GetString().Should().Be("قالب تاني");
        changed.GetProperty("days").EnumerateArray().Should().HaveCount(7).And.OnlyContain(d => d.GetProperty("plannedMeals").GetArrayLength() == 1);
        RiceOf(await PtTestGym.DataAsync(trainee, Today)).Should().Be(230, "the client's plan is theirs");

        await DataOfAsync(await coach.DeleteAsync($"{Templates}/{id}"));
        (await PtTestGym.DataAsync(coach, Templates)).GetArrayLength().Should().Be(0);
        (await coach.GetAsync($"{Templates}/{id}")).StatusCode.Should().Be(HttpStatusCode.NotFound);
        RiceOf(await PtTestGym.DataAsync(trainee, Today)).Should().Be(230);
        await ShouldHearOfADietAsync(trainee, times: 1);
    }

    [Fact]
    public async Task Nobody_else_sees_gives_or_changes_a_coachs_template()
    {
        var (coach, trainee) = await StartAsync();
        var id = await CreateAsync(coach);
        var colleague = WithGym(CreateTrainerClient(Guid.NewGuid(), GymId));

        (await PtTestGym.DataAsync(colleague, Templates)).GetArrayLength().Should().Be(0);
        foreach (var answer in new[]
                 {
                     await colleague.GetAsync($"{Templates}/{id}"),
                     await colleague.PutAsJsonAsync($"{Templates}/{id}", Written("مسروق", 100)),
                     await colleague.DeleteAsync($"{Templates}/{id}"),
                     await ShareAsync(colleague, id),
                     await colleague.GetAsync($"{Nutrition}/meal-plans/{id}"),
                     await trainee.GetAsync($"{Nutrition}/meal-plans/{id}"),
                 })
            answer.StatusCode.Should().Be(HttpStatusCode.NotFound, answer.RequestMessage?.RequestUri?.ToString());
        (await PtTestGym.DataAsync(trainee, $"{Nutrition}/meal-plans?trainerId={CoachId}&gymId={GymId}")).GetArrayLength().Should().Be(0);
        (await trainee.GetAsync(Templates)).StatusCode.Should().Be(HttpStatusCode.Forbidden);
    }

    [Fact]
    public async Task A_size_too_far_or_someone_elses_client_gives_nothing()
    {
        var (coach, trainee) = await StartAsync();
        var id = await CreateAsync(coach);

        (await ShareAsync(coach, id, calories: 600)).StatusCode.Should().Be(HttpStatusCode.BadRequest);
        var withStranger = await coach.PostAsJsonAsync($"{Templates}/{id}/share",
            new { clients = new[] { new { clientId = TraineeId }, new { clientId = Guid.NewGuid() } } });
        withStranger.StatusCode.Should().Be(HttpStatusCode.Forbidden);
        (await PtTestGym.DataAsync(trainee, Today)).ValueKind.Should().Be(JsonValueKind.Null);
    }

    [Fact]
    public async Task What_the_coach_previews_is_what_the_client_gets()
    {
        var (coach, trainee) = await StartAsync();
        var id = await CreateAsync(coach);

        var days = await PtTestGym.DataAsync(coach, $"{Templates}/{id}/preview?calories=1800");
        await DataOfAsync(await ShareAsync(coach, id, calories: 1800));

        days.GetArrayLength().Should().Be(7);
        days[0].GetProperty("plannedMeals")[0].GetProperty("foodItems")[0].GetProperty("quantity").GetDecimal()
            .Should().Be(RiceOf(await PtTestGym.DataAsync(trainee, Today)));
    }

    // The newest plan given is the one the client follows, and the one the coach is told of before the next.
    [Fact]
    public async Task A_second_template_takes_the_place_of_the_first()
    {
        var (coach, trainee) = await StartAsync();
        await DataOfAsync(await ShareAsync(coach, await CreateAsync(coach)));
        var second = (await DataOfAsync(await coach.PostAsJsonAsync(Templates, Written("تضخيم", grams: 360)))).GetProperty("id").GetGuid();

        await DataOfAsync(await ShareAsync(coach, second));

        var today = await PtTestGym.DataAsync(trainee, Today);
        (today.GetProperty("planName").GetString(), RiceOf(today)).Should().Be(("تضخيم", 360));
        (await ClientAsync(coach)).GetProperty("planName").GetString().Should().Be("تضخيم");
        (await PtTestGym.DataAsync(coach, Templates)).EnumerateArray().Select(t => t.GetProperty("name").GetString())
            .Should().BeEquivalentTo("تضخيم", "تنشيف الكابتن");
    }

    [Fact]
    public async Task A_coach_who_is_erased_takes_their_templates_and_the_client_keeps_their_plan()
    {
        var (coach, trainee) = await StartAsync();
        await DataOfAsync(await ShareAsync(coach, await CreateAsync(coach)));

        using (var scope = Factory.Services.CreateScope())
            await scope.ServiceProvider.GetServices<IUserDataEraser>().Single(e => e.ModuleName == "Nutrition").EraseAsync(CoachId);

        (await PtTestGym.DataAsync(coach, Templates)).GetArrayLength().Should().Be(0);
        RiceOf(await PtTestGym.DataAsync(trainee, Today)).Should().Be(300);
    }

    // ------------------------------------------------------------------ helpers

    private static decimal RiceOf(JsonElement today) =>
        today.GetProperty("meals")[0].GetProperty("meal").GetProperty("foodItems")[0].GetProperty("quantity").GetDecimal();

    private static async Task<Guid> CreateAsync(HttpClient coach) =>
        (await DataOfAsync(await coach.PostAsJsonAsync(Templates, Written("تنشيف الكابتن", grams: 300)))).GetProperty("id").GetGuid();

    private Task<HttpResponseMessage> ShareAsync(HttpClient coach, Guid id, int? calories = null) =>
        coach.PostAsJsonAsync($"{Templates}/{id}/share", new { clients = new[] { new { clientId = TraineeId, calories } } });

    private async Task<JsonElement> ClientAsync(HttpClient coach) =>
        (await PtTestGym.DataAsync(coach, $"{Nutrition}/diet-clients")).EnumerateArray()
            .Single(c => c.GetProperty("clientId").GetGuid() == TraineeId);

    private static object Written(string name, decimal grams) => new
    {
        name,
        target = new { calories = 2000, proteinGrams = 100, carbsGrams = 200, fatGrams = 50 },
        days = Enum.GetNames<DayOfWeek>().Select(day => new
        {
            dayOfWeek = day.ToLowerInvariant(),
            meals = new[]
            {
                new
                {
                    mealType = "Lunch", name = "الغدا: رز",
                    foods = new[] { new { name = "رز مطبوخ (Cooked rice)", quantity = grams, unit = "g", calories = grams * 20 / 3, protein = 8, carbs = 86, fat = 1 } },
                },
            },
        }),
    };
}
