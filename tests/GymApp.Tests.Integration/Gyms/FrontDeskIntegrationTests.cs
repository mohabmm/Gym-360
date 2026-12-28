using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Modules.Gyms.Application.Contracts;
using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Modules.Gyms.Domain.Enums;
using GymApp.Modules.Gyms.Domain.ValueObjects;
using GymApp.Modules.Gyms.Infrastructure.Data;
using GymApp.Modules.Gyms.Shared;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Tests.Integration.Abstractions;
using GymApp.Tests.Integration.Pt;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.Gyms;

/// <summary>The desk's day: who came in, finding a member, stopping one, and the gym's notices.</summary>
public sealed class FrontDeskIntegrationTests : BaseIntegrationTest
{
    private Guid _gymId;
    private User _mona = default!;
    private User _other = default!;
    private HttpClient _owner = default!;

    public FrontDeskIntegrationTests(IntegrationTestWebAppFactory factory)
        : base(factory) { }

    public override async Task InitializeAsync()
    {
        _mona = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainee);
        _other = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainee);
        _gymId = await PtTestGym.RegisterAsync(Factory.Services, Guid.NewGuid(), FeatureRegistry.BusinessPreset);
        _owner = CreateGymOwnerClient(gymId: _gymId);
        await AddMemberAsync(_mona, new("M-1042", "Ladies"));
        await AddMemberAsync(_other, new("K-2000", "Mixed"));
    }

    private string Gym(string rest) => $"api/v1/gyms/{_gymId}/{rest}";

    private sealed record Membership(string MemberNumber, string Section);

    private Task AddMemberAsync(User user, Membership membership) =>
        _owner.PostAsync(Gym("members"), new { userId = user.Id, membership.MemberNumber, membership.Section }).ShouldBeAsync(HttpStatusCode.OK);

    private Task<HttpResponseMessage> CheckInAsync(string memberNumber) =>
        _owner.PostAsync(Gym("check-in"), new { method = "MemberNumber", memberNumber });

    // ── check-ins ───────────────────────────────────────────────────────

    [Theory]
    [InlineData("1042")]
    [InlineData(" m-1042 ")]
    public async Task A_member_gets_in_once_a_day_with_the_number_as_people_type_it(string typed)
    {
        var letIn = await (await CheckInAsync(typed)).DataAsync(HttpStatusCode.Created);

        letIn.GetProperty("memberName").GetString().Should().Be("Mona Adel");
        (await CheckInAsync("M-1042").ErrorCodeAsync()).Should().Be("Gyms.DuplicateCheckIn");
        await CheckInAsync("999").ShouldBeAsync(HttpStatusCode.BadRequest);
        (await _owner.GetDataAsync(Gym("check-ins?page=1&pageSize=10"))).GetProperty("totalCount").GetInt32().Should().Be(1);
    }

    // The numbers we give are 0001, 0002…: the desk typed 42 and was told there is no such member.
    [Theory]
    [InlineData("42")]
    [InlineData("٤٢")]
    [InlineData("٠٠٤٢")]
    [InlineData("0042")]
    public async Task Member_0042_gets_in_with_42_in_either_digits(string typed)
    {
        var huda = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainee);
        await AddMemberAsync(huda, new("0042", "Womens"));

        await CheckInAsync(typed).ShouldBeAsync(HttpStatusCode.Created);

        (await CheckInAsync("0042").ErrorCodeAsync()).Should().Be("Gyms.DuplicateCheckIn");
    }

    // A gym that brought its own numbers can have both a 7 and an 0007.
    [Fact]
    public async Task The_number_exactly_as_written_wins_over_a_longer_spelling()
    {
        var (seven, longSeven) = (await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainee), await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainee));
        await AddMemberAsync(seven, new("7", "Mens"));
        await AddMemberAsync(longSeven, new("0007", "Mens"));

        await CheckInAsync("7").ShouldBeAsync(HttpStatusCode.Created);
        await CheckInAsync("0007").ShouldBeAsync(HttpStatusCode.Created);
        (await CheckInAsync("7").ErrorCodeAsync()).Should().Be("Gyms.DuplicateCheckIn");
    }

    [Fact]
    public async Task Coming_in_counts_for_the_members_own_check_in_streak()
    {
        await CheckInAsync("1042").ShouldBeAsync(HttpStatusCode.Created);

        await ApiCalls.EventuallyAsync(async () => await CheckInStreakAsync(_mona) == 1, "the member's progress page shows today's visit");
        (await CheckInStreakAsync(_other)).Should().Be(0);
    }

    private async Task<int> CheckInStreakAsync(User member) =>
        (await CreateTraineeClient(member.Id, _gymId).GetDataAsync($"api/v1/progress/dashboard?gymId={_gymId}"))
            .GetProperty("currentCheckInStreak").GetInt32();

    [Fact]
    public async Task A_frozen_member_is_stopped_at_the_door_until_unfrozen()
    {
        var checker = GetService<IGymMembershipChecker>();
        await _owner.PostAsync(Gym($"members/{_mona.Id}/freeze"), new { }).ShouldBeAsync(HttpStatusCode.OK);

        (await CheckInAsync("1042").ErrorCodeAsync()).Should().Be("Gyms.MemberFrozen");
        (await checker.IsMemberFrozenAsync(_gymId, _mona.Id)).Should().BeTrue();
        (await checker.IsMemberFrozenAsync(_gymId, _other.Id)).Should().BeFalse();
        (await FoundAsync("status=frozen")).Should().Equal(_mona.Id);

        await _owner.PostAsync(Gym($"members/{_mona.Id}/unfreeze"), new { }).ShouldBeAsync(HttpStatusCode.OK);
        await CheckInAsync("1042").ShouldBeAsync(HttpStatusCode.Created);
    }

    private async Task SeedVisitsAsync(User member, params DateTime[] times)
    {
        using var scope = Factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<GymsDbContext>();
        foreach (var time in times)
        {
            var visit = CheckIn.Create(_gymId, member.Id, CheckInMethod.Manual, null);
            db.Entry(visit).Property(c => c.CheckedInAt).CurrentValue = time;
            db.Add(visit);
        }
        await db.SaveChangesAsync();
    }

    private static DateTime Utc(int day, int hour) => new(2026, 6, day, hour, 0, 0, DateTimeKind.Utc);

    [Fact]
    public async Task The_visit_history_is_newest_first_by_page_and_by_date()
    {
        await SeedVisitsAsync(_mona, Utc(1, 10), Utc(3, 10));
        await SeedVisitsAsync(_other, Utc(2, 10));

        (Visits(await _owner.GetDataAsync(Gym("check-ins?page=1&pageSize=2")))).Should().Equal(Utc(3, 10), Utc(2, 10));
        (Visits(await _owner.GetDataAsync(Gym("check-ins?page=2&pageSize=2")))).Should().Equal(Utc(1, 10));
        (Visits(await _owner.GetDataAsync(Gym("check-ins?page=1&pageSize=9&from=2026-06-02T10:00:00Z&to=2026-06-03T09:59:00Z")))).Should().Equal(Utc(2, 10));

        var mona = CreateTraineeClient(_mona.Id, _gymId);
        (Visits(await mona.GetDataAsync(Gym("check-ins/me")))).Should().Equal(Utc(3, 10), Utc(1, 10));
        await mona.GetAsync(Gym("check-ins?page=1&pageSize=9")).ShouldBeAsync(HttpStatusCode.Forbidden);
    }

    [Fact]
    public async Task A_strange_page_number_is_not_a_server_error()
    {
        foreach (var url in new[] { "check-ins?page=-1&pageSize=20", "check-ins?page=1&pageSize=0", "announcements?page=-1&pageSize=20" })
        {
            var page = await _owner.GetDataAsync(Gym(url));

            page.GetProperty("page").GetInt32().Should().Be(1, url);
            page.GetProperty("pageSize").GetInt32().Should().BePositive(url);
        }
    }

    private static List<DateTime> Visits(JsonElement page) =>
        Items(page).Select(v => v.GetProperty("checkedInAt").GetDateTime().ToUniversalTime()).ToList();

    private static IEnumerable<JsonElement> Items(JsonElement page) => page.GetProperty("items").EnumerateArray();

    [Fact]
    public async Task Busy_hours_are_counted_in_the_gyms_own_time()
    {
        // 22:30 UTC on Monday the 1st is 01:30 on Tuesday in Cairo's summer.
        await SeedVisitsAsync(_mona, Utc(1, 22).AddMinutes(30), Utc(5, 15));
        await SeedVisitsAsync(_other, Utc(1, 22), Utc(20, 15));

        var busy = await GetService<IGymQueryService>().GetPeakHoursAsync(
            new GymId(_gymId), Utc(1, 0), Utc(20, 15), timezoneOffsetMinutes: 180);

        busy!.TotalCheckIns.Should().Be(3, "the visit at the closing moment belongs to the next range");
        busy.Buckets.Select(b => (b.DayOfWeek, b.Hour, b.Count)).Should().Equal((2, 1, 2), (5, 18, 1));
    }

    // ── finding a member ────────────────────────────────────────────────

    private async Task<List<Guid>> FoundAsync(string filter) =>
        Items(await _owner.GetDataAsync(Gym($"members?page=1&pageSize=20&{filter}")))
            .Select(m => m.GetProperty("memberId").GetGuid()).ToList();

    [Fact]
    public async Task The_desk_finds_a_member_by_number_section_or_state()
    {
        (await FoundAsync("search=m-10")).Should().Equal(_mona.Id);
        (await FoundAsync("search=" + Uri.EscapeDataString("m-١٠"))).Should().Equal([_mona.Id], "the desk types on an Arabic keyboard");
        (await FoundAsync("search=m-10&status=active")).Should().Equal(_mona.Id);
        (await FoundAsync("search=m-10&status=inactive")).Should().BeEmpty();
        (await FoundAsync("section=ladies")).Should().Equal(_mona.Id);
        (await FoundAsync("section=ladies&search=k-20")).Should().BeEmpty();
        (await FoundAsync("status=expired")).Should().BeEmpty();
        (await FoundAsync("status=active")).Should().BeEquivalentTo(new[] { _mona.Id, _other.Id });
    }

    [Fact]
    public async Task A_text_too_long_for_the_file_is_refused_not_a_server_error()
    {
        var tooLong = new string('x', 61);

        await _owner.PutAsJsonAsync(Gym($"members/{_mona.Id}"), new { section = tooLong }).ShouldBeAsync(HttpStatusCode.BadRequest);
        await _owner.PostAsync(Gym("members"), new { userId = Guid.NewGuid(), section = tooLong }).ShouldBeAsync(HttpStatusCode.BadRequest);
        await _owner.PostAsync(Gym("members"), new { userId = Guid.NewGuid(), memberNumber = new string('1', 41) }).ShouldBeAsync(HttpStatusCode.BadRequest);

        (await FoundAsync("section=ladies")).Should().Equal(_mona.Id);
    }

    // ── notices ─────────────────────────────────────────────────────────

    private async Task<Guid> PostNoticeAsync(string title) =>
        (await (await _owner.PostAsync(Gym("announcements"),
            new { title, content = "Until Friday", category = "Schedule", targetAudience = "All" })).DataAsync(HttpStatusCode.Created)).GetGuid();

    private async Task<List<string>> NoticesAsync(HttpClient client) =>
        Notices(await client.GetDataAsync(Gym("announcements?page=1&pageSize=20")));

    private static List<string> Notices(JsonElement page) =>
        Items(page)
            .Select(a => $"{a.GetProperty("title").GetString()}/{a.GetProperty("content").GetString()}/{a.GetProperty("category").GetString()}").ToList();

    [Fact]
    public async Task A_notice_can_be_corrected_taken_down_and_put_back()
    {
        var member = CreateTraineeClient(_mona.Id, _gymId);
        var notice = Gym($"announcements/{await PostNoticeAsync("Pool closed")}");

        await _owner.PutAsJsonAsync(notice, new { title = "Pool open", body = "From Saturday" }).ShouldBeAsync(HttpStatusCode.NoContent);
        await _owner.PutAsJsonAsync(notice, new { title = "" }).ShouldBeAsync(HttpStatusCode.BadRequest);
        await _owner.PutAsJsonAsync(notice, new { title = new string('x', 301) }).ShouldBeAsync(HttpStatusCode.BadRequest);
        (await NoticesAsync(member)).Should().Equal("Pool open/From Saturday/Schedule");

        await _owner.PutAsJsonAsync(notice, new { isActive = false }).ShouldBeAsync(HttpStatusCode.NoContent);
        (await NoticesAsync(member)).Should().BeEmpty();
        await _owner.PutAsJsonAsync(notice, new { isActive = true }).ShouldBeAsync(HttpStatusCode.NoContent);
        (await NoticesAsync(member)).Should().HaveCount(1);
    }

    [Fact]
    public async Task A_deleted_notice_is_gone_and_only_its_own_gym_can_delete_it()
    {
        var kept = await PostNoticeAsync("First");
        var deleted = await PostNoticeAsync("Second");
        Notices(await _owner.GetDataAsync(Gym("announcements?page=2&pageSize=1"))).Should().Equal("First/Until Friday/Schedule");
        var otherGym = (await GymSeed.ActiveGymAsync(Factory.Services)).Id;

        await CreateGymOwnerClient(gymId: otherGym).DeleteAsync($"api/v1/gyms/{otherGym}/announcements/{kept}").ShouldBeAsync(HttpStatusCode.NotFound);
        await _owner.DeleteAsync(Gym($"announcements/{deleted}")).ShouldBeAsync(HttpStatusCode.NoContent);
        await _owner.DeleteAsync(Gym($"announcements/{deleted}")).ShouldBeAsync(HttpStatusCode.NotFound);

        (await NoticesAsync(_owner)).Should().Equal("First/Until Friday/Schedule");
    }
}
