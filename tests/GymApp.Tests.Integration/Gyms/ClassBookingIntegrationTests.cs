using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Modules.Gyms.Infrastructure.Data;
using GymApp.Tests.Integration.Abstractions;
using GymApp.Tests.Integration.Pt;
using Microsoft.EntityFrameworkCore;

namespace GymApp.Tests.Integration.Gyms;

/// <summary>Group classes from the timetable to the member's booking, over HTTP as the apps do it.</summary>
public sealed class ClassBookingIntegrationTests : BaseIntegrationTest
{
    private readonly Guid _memberId = Guid.NewGuid();
    private Guid _gymId;
    private HttpClient _owner = default!;

    public ClassBookingIntegrationTests(IntegrationTestWebAppFactory factory)
        : base(factory) { }

    public override async Task InitializeAsync()
    {
        _gymId = await PtTestGym.RegisterAsync(Factory.Services, _memberId, FeatureRegistry.BusinessPreset);
        _owner = CreateGymOwnerClient(gymId: _gymId);
    }

    private string Classes(string rest = "") => $"api/v1/gyms/{_gymId}/classes{rest}";

    private static object Yoga(int capacity, bool waitlistEnabled, string name = "Yoga") => new
    {
        name,
        description = "Gentle flow",
        trainerId = Guid.NewGuid(),
        schedule = new { dayOfWeek = "Monday", startTime = "18:30:00", durationMinutes = 60, isRecurring = true },
        capacity,
        waitlistEnabled
    };

    private async Task<Guid> CreateClassAsync(int capacity, bool waitlistEnabled = false) =>
        (await (await _owner.PostAsync(Classes(), Yoga(capacity, waitlistEnabled))).DataAsync(HttpStatusCode.Created)).GetGuid();

    private Task<HttpResponseMessage> BookAsync(Guid classId, Guid memberId) =>
        CreateTraineeClient(memberId, _gymId).PostAsync(Classes($"/{classId}/book"), new { });

    private Task<JsonElement> ReadAsync(Guid classId) => _owner.GetDataAsync(Classes($"/{classId}"));

    [Fact]
    public async Task A_member_books_the_last_place_and_the_next_one_waits()
    {
        var classId = await CreateClassAsync(capacity: 1, waitlistEnabled: true);
        var late = Guid.NewGuid();

        await BookAsync(classId, _memberId).ShouldBeAsync(HttpStatusCode.OK);
        await BookAsync(classId, _memberId).ShouldBeAsync(HttpStatusCode.BadRequest);
        await BookAsync(classId, late).ShouldBeAsync(HttpStatusCode.OK);

        (await ReadAsync(classId)).GetProperty("bookedCount").GetInt32().Should().Be(1);
        (await _owner.GetDataAsync(Classes($"/{classId}/waitlist"))).EnumerateArray()
            .Select(m => m.GetProperty("memberId").GetGuid()).Should().Equal(late);
    }

    [Fact]
    public async Task A_full_class_without_a_waiting_list_says_so()
    {
        var classId = await CreateClassAsync(capacity: 1);
        await BookAsync(classId, _memberId).ShouldBeAsync(HttpStatusCode.OK);

        (await BookAsync(classId, Guid.NewGuid()).ErrorCodeAsync()).Should().Be("Gyms.ClassFull");
    }

    [Fact]
    public async Task A_cancelled_place_is_free_again()
    {
        var classId = await CreateClassAsync(capacity: 1);
        await BookAsync(classId, _memberId).ShouldBeAsync(HttpStatusCode.OK);
        var bookingId = await GetService<GymsDbContext>().ClassBookings.Where(b => b.GymClassId == classId).Select(b => b.Id).SingleAsync();
        var member = CreateTraineeClient(_memberId, _gymId);
        var booking = Classes($"/{classId}/bookings/{bookingId}");

        await member.DeleteAsync(booking).ShouldBeAsync(HttpStatusCode.NoContent);
        await member.DeleteAsync(booking).ShouldBeAsync(HttpStatusCode.NotFound);

        await BookAsync(classId, Guid.NewGuid()).ShouldBeAsync(HttpStatusCode.OK);
        (await BookAsync(classId, _memberId).ErrorCodeAsync()).Should().Be("Gyms.ClassFull");
    }

    [Fact]
    public async Task Changing_a_class_keeps_the_people_booked_into_it()
    {
        var classId = await CreateClassAsync(capacity: 5);
        await BookAsync(classId, _memberId).ShouldBeAsync(HttpStatusCode.OK);

        await _owner.PutAsJsonAsync(Classes($"/{classId}"), Yoga(8, true, "Power yoga")).ShouldBeAsync(HttpStatusCode.NoContent);

        var saved = await ReadAsync(classId);
        saved.GetProperty("name").GetString().Should().Be("Power yoga");
        saved.GetProperty("capacity").GetInt32().Should().Be(8);
        saved.GetProperty("waitlistEnabled").GetBoolean().Should().BeTrue();
        saved.GetProperty("bookedCount").GetInt32().Should().Be(1);
        saved.GetProperty("schedule").GetProperty("startTime").GetString().Should().StartWith("18:30");
    }

    [Fact]
    public async Task Nobody_reaches_a_class_through_another_gyms_address()
    {
        var classId = await CreateClassAsync(capacity: 5);
        var otherGym = (await GymSeed.ActiveGymAsync(Factory.Services)).Id;
        var stranger = CreateTraineeClient(Guid.NewGuid(), otherGym);

        await stranger.PostAsync($"api/v1/gyms/{otherGym}/classes/{classId}/book", new { }).ShouldBeAsync(HttpStatusCode.NotFound);
        await stranger.DeleteAsync($"api/v1/gyms/{otherGym}/classes/{classId}/bookings/{Guid.NewGuid()}").ShouldBeAsync(HttpStatusCode.NotFound);

        (await ReadAsync(classId)).GetProperty("bookedCount").GetInt32().Should().Be(0);
    }
}
