using System.Net;
using System.Net.Http.Json;
using GymApp.Api.Startup.StartOver;
using GymApp.Common.Application.Backup;
using GymApp.Common.Application.Tenancy;
using GymApp.Common.Infrastructure.Authentication;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Tests.Integration.Abstractions;
using Microsoft.AspNetCore.TestHost;
using Microsoft.Data.SqlClient;
using Microsoft.Extensions.DependencyInjection;
using NSubstitute;
using NSubstitute.ExceptionExtensions;

namespace GymApp.Tests.Integration.HardTenancy;

/// <summary>One member and one coach start over: nothing of theirs stays, everything of everybody else does.</summary>
public sealed class StartOverTests(HardTenancyWebAppFactory factory) : HardTenancyTest(factory)
{
    private static readonly string[] Modules =
        ["Gyms", "Training", "Communication", "Gamification", "Billing", "Scheduling", "Progress", "Nutrition"];

    private sealed record Person(string Email, string Phone)
    {
        /// <summary>Their account, once they were added.</summary>
        public Guid Id { get; init; }

        public static Person New() => new($"p-{Guid.NewGuid():N}@test.local", AccountSeed.NewPhone());
    }

    private static StartOverRequest Request(Person member, Person coach, DateTime? askedAt = null) => new(
        $"test-{Guid.NewGuid():N}",
        askedAt ?? DateTime.UtcNow.AddMinutes(1),
        AccountMark.Of("Trainee", member.Email),
        AccountMark.Of("Trainer", coach.Email));

    private Task<bool> StartOverAsync(StartOverRequest request) => StartOverRunner.RunAsync(Factory.Services, request);

    private async Task<Person> AddAsync(GymRegistration gym, Person person, string kind)
    {
        var added = await DataAsync(await StaffClient(gym).PostAsJsonAsync($"api/v1/identity/users/{kind}", new
        {
            firstName = "Sara", lastName = "Adel", phone = person.Phone, email = person.Email,
        }));
        await RunJobAsync("ProcessOutboxMessagesJob");
        return person with { Id = added.GetProperty("userId").GetGuid() };
    }

    private Task<Person> AddMemberAsync(GymRegistration gym, Person person) => AddAsync(gym, person, "staff-create");

    private async Task<Person> AddCoachAsync(GymRegistration gym, Person person)
    {
        var coach = await AddAsync(gym, person, "staff-create-trainer");
        (await StaffClient(gym).PostAsJsonAsync($"api/v1/gyms/{gym.GymId}/trainers", new { trainerId = coach.Id })).EnsureSuccessStatusCode();
        return coach;
    }

    private async Task<Guid> SellAsync(GymRegistration gym, Person member, Person coach) =>
        (await DataAsync(await StaffClient(gym).PostAsJsonAsync("api/v1/billing/packages/quick-assign", new
        {
            gymId = gym.GymId, trainerId = coach.Id, memberId = member.Id, sessionCount = 8, totalPrice = 1600, paymentMethod = "Cash",
        }))).GetGuid();

    private HttpClient CoachClient(GymRegistration gym, Person coach) =>
        ClientFor(new AccessTokenClaims(coach.Id, "coach@test.local", "trainer")
        {
            GymId = gym.GymId, SchemaPrefix = gym.SchemaPrefix, PrincipalType = "Trainer",
        });

    private async Task RecordSessionAsync(GymRegistration gym, Person member, Person coach)
    {
        (await CoachClient(gym, coach).PostAsJsonAsync("api/v1/scheduling/sessions/quick-log", new { memberId = member.Id, notes = "Bench" })).EnsureSuccessStatusCode();
        await RunJobAsync("ProcessOutboxMessagesJob");
    }

    private async Task<List<Guid>> MembersAsync(GymRegistration gym) =>
        (await GetDataAsync(StaffClient(gym), $"api/v1/gyms/{gym.GymId}/members?page=1&pageSize=50")).GetProperty("items").Column<Guid>("memberId");

    private async Task<int> CountAsync(string sql) => (int)(await SqlAsync(sql))!;

    private Task<int> AccountsAsync(params Person[] people) =>
        CountAsync($"SELECT COUNT(*) FROM [identity].users WHERE Id IN ({string.Join(',', people.Select(p => $"'{p.Id}'"))})");

    /// <summary>A gym with the two people and somebody else, a package and a session of each pair.</summary>
    private async Task<World> OpenWorldAsync()
    {
        var gym = await OpenGymAsync();
        var world = new World
        {
            Gym = gym,
            Member = await AddMemberAsync(gym, Person.New()),
            Coach = await AddCoachAsync(gym, Person.New()),
            OtherMember = await AddMemberAsync(gym, Person.New()),
            OtherCoach = await AddCoachAsync(gym, Person.New()),
            ClientOfTheCoach = await AddMemberAsync(gym, Person.New()),
        };
        await SellAsync(gym, world.Member, world.Coach);
        await RecordSessionAsync(gym, world.Member, world.Coach);
        await SellAsync(gym, world.ClientOfTheCoach, world.Coach);
        await SellAsync(gym, world.OtherMember, world.OtherCoach);
        await RecordSessionAsync(gym, world.OtherMember, world.OtherCoach);
        return world;
    }

    private sealed record World
    {
        public required GymRegistration Gym { get; init; }
        public required Person Member { get; init; }
        public required Person Coach { get; init; }
        public required Person OtherMember { get; init; }
        public required Person OtherCoach { get; init; }
        public required Person ClientOfTheCoach { get; init; }

        public StartOverRequest Request(DateTime? askedAt = null) => StartOverTests.Request(Member, Coach, askedAt);
    }

    [Fact]
    public async Task No_table_names_either_of_them_any_more_and_everybody_elses_rows_are_all_there()
    {
        var gym = await OpenGymAsync();
        var (member, coach) = (await AddMemberAsync(gym, Person.New()), await AddCoachAsync(gym, Person.New()));
        var somebodyElse = Person.New() with { Id = Guid.NewGuid() };
        var rows = new PersonRows(Factory.ConnectionString);
        var places = await rows.FindAsync(Modules.Select(m => $"{gym.SchemaPrefix}_{m.ToLowerInvariant()}").ToArray());
        places.Should().HaveCountGreaterThan(40, "every module of the gym is asked about");
        foreach (var place in places)
        {
            foreach (var person in new[] { member, coach, somebodyElse })
                await rows.PutAsync(place, person.Id);
        }

        (await StartOverAsync(Request(member, coach))).Should().BeTrue();

        (await rows.NamingAsync(places, member.Id)).Should().BeEmpty();
        (await rows.NamingAsync(places, coach.Id)).Should().BeEmpty();
        (await rows.NamingAsync(places, somebodyElse.Id)).Should().BeEquivalentTo(places.Select(p => p.Name));
        (await AnywhereAsync(gym, somebodyElse)).Should().Contain("sessions.MemberId", "the search does find an id that is there");
        (await AnywhereAsync(gym, member)).Should().BeEmpty("no text may still hold the id either");
        (await AnywhereAsync(gym, coach)).Should().BeEmpty("no text may still hold the id either");
    }

    /// <summary>Every column of this gym and of the shared tables that still holds the id, alone or inside a text.</summary>
    private async Task<string> AnywhereAsync(GymRegistration gym, Person person) => await SqlAsync($"""
        SET NOCOUNT ON;
        DECLARE @found nvarchar(max) = N'', @place nvarchar(400), @sql nvarchar(max), @hit int;
        DECLARE places CURSOR LOCAL FAST_FORWARD FOR
            SELECT s.name + '.' + t.name + '.' + c.name,
                N'SELECT @hit = COUNT(*) FROM ' + QUOTENAME(s.name) + N'.' + QUOTENAME(t.name)
                + N' WHERE CONVERT(nvarchar(max), ' + QUOTENAME(c.name) + N') LIKE ''%{person.Id}%'''
            FROM sys.columns c JOIN sys.tables t ON t.object_id = c.object_id JOIN sys.schemas s ON s.schema_id = t.schema_id
            JOIN sys.types ty ON ty.user_type_id = c.user_type_id
            WHERE ty.name IN ('uniqueidentifier', 'nvarchar') AND (s.name LIKE '{gym.SchemaPrefix}[_]%' OR s.name NOT LIKE 'g[0-9]%');
        OPEN places;
        FETCH NEXT FROM places INTO @place, @sql;
        WHILE @@FETCH_STATUS = 0
        BEGIN
            EXEC sp_executesql @sql, N'@hit int OUTPUT', @hit OUTPUT;
            IF @hit > 0 SET @found += @place + N' ';
            FETCH NEXT FROM places INTO @place, @sql;
        END;
        SELECT @found;
        """) as string ?? "no answer";

    [Fact]
    public async Task The_others_keep_their_packages_sessions_and_money_and_the_gyms_lists_hold_only_them()
    {
        var world = await OpenWorldAsync();
        var g = world.Gym.SchemaPrefix;

        (await StartOverAsync(world.Request())).Should().BeTrue();

        (await AccountsAsync(world.Member, world.Coach)).Should().Be(0);
        (await AccountsAsync(world.OtherMember, world.OtherCoach, world.ClientOfTheCoach)).Should().Be(3);
        (await MembersAsync(world.Gym)).Should().BeEquivalentTo([world.OtherMember.Id, world.ClientOfTheCoach.Id]);
        var page = await GetDataAsync(StaffClient(world.Gym), $"api/v1/gyms/{world.Gym.GymId}");
        (page.GetProperty("memberCount").GetInt32(), page.GetProperty("trainerCount").GetInt32()).Should().Be((2, 1));
        foreach (var table in new[] { "billing.session_packages", "billing.payments", "billing.package_usage", "scheduling.sessions" })
            (await CountAsync($"SELECT COUNT(*) FROM [{g}_{table.Replace(".", "].")}")).Should().Be(1, $"{table} keeps the one of the other member and the other coach");
        await SellAsync(world.Gym, world.ClientOfTheCoach, world.OtherCoach);
    }

    [Fact]
    public async Task The_same_emails_and_phones_are_added_again_and_find_nothing_of_before()
    {
        var world = await OpenWorldAsync();
        (await StartOverAsync(world.Request())).Should().BeTrue();

        var (member, coach) = (await AddMemberAsync(world.Gym, world.Member), await AddCoachAsync(world.Gym, world.Coach));

        new[] { member.Id, coach.Id }.Should().NotContain([world.Member.Id, world.Coach.Id]);
        (await GetDataAsync(CoachClient(world.Gym, coach), "api/v1/billing/packages/my-clients")).ToString().Should().NotContain("memberId");
        await SellAsync(world.Gym, member, coach);
        await RecordSessionAsync(world.Gym, member, coach);
        (await GetDataAsync(CoachClient(world.Gym, coach), "api/v1/billing/packages/my-clients")).ToString().Should().Contain(member.Id.ToString());
    }

    // Every deploy and every restart runs it again.
    [Fact]
    public async Task The_new_accounts_are_never_deleted_not_even_when_the_note_that_it_was_done_is_lost()
    {
        var world = await OpenWorldAsync();
        var request = world.Request(DateTime.UtcNow);
        (await StartOverAsync(request)).Should().BeTrue();
        var (member, coach) = (await AddMemberAsync(world.Gym, world.Member), await AddCoachAsync(world.Gym, world.Coach));

        (await StartOverAsync(request)).Should().BeFalse("it was done");
        await SqlAsync($"DELETE [identity].platform_settings WHERE [Key] = '{request.Key}'");
        (await StartOverAsync(request)).Should().BeFalse("the accounts are newer than the request");

        (await AccountsAsync(member, coach)).Should().Be(2);
    }

    // The copy is taken before the deletion, so a database restored from it looks as if nothing was done yet.
    [Fact]
    public async Task A_day_later_it_is_over_so_a_restored_copy_keeps_what_it_holds()
    {
        var world = await OpenWorldAsync();
        var old = world.Request(DateTime.UtcNow.AddDays(-1).AddMinutes(-1));
        await SqlAsync($"UPDATE [identity].users SET created_at = DATEADD(day, -7, created_at) WHERE Id IN ('{world.Member.Id}', '{world.Coach.Id}')");

        (await StartOverAsync(old)).Should().BeFalse();
        (await AccountsAsync(world.Member, world.Coach)).Should().Be(2);

        (await StartOverAsync(world.Request(DateTime.UtcNow.AddHours(-23)))).Should().BeTrue("only its age stopped it");
    }

    [Fact]
    public async Task Notices_to_others_about_them_go_and_the_rest_stay()
    {
        var world = await OpenWorldAsync();
        var g = world.Gym.SchemaPrefix;
        var payment = await SqlAsync($"SELECT TOP 1 Id FROM [{g}_billing].payments WHERE MemberId = '{world.Member.Id}'");
        await SqlAsync($"DELETE [{g}_communication].notifications");
        foreach (var (type, data) in new[] { ("about", world.Member.Id.ToString()), ("payment", payment!.ToString()!.ToUpperInvariant()), ("stays", world.OtherMember.Id.ToString()) })
            await SqlAsync($$"""
                INSERT [{{g}}_communication].notifications (Id, UserId, GymId, Title, Body, Type, data, IsRead, IsPushSent, CreatedAt)
                VALUES (NEWID(), '{{world.OtherMember.Id}}', '{{world.Gym.GymId}}', 'x', 'x', '{{type}}', '{"id":"{{data}}"}', 0, 0, SYSUTCDATETIME())
                """);

        (await StartOverAsync(world.Request())).Should().BeTrue();

        (await SqlAsync($"SELECT STRING_AGG(Type, ',') FROM [{g}_communication].notifications")).Should().Be("stays");
    }

    private async Task DeployAsync(StartOverRequest request)
    {
        await using var server = Factory.WithWebHostBuilder(host => host.ConfigureTestServices(services => services.AddSingleton(request)));
        await HardTenancyWebAppFactory.PauseSchedulerAsync(server.Services);
    }

    [Fact]
    public async Task A_deploy_carries_it_out_and_the_next_one_leaves_the_new_accounts_alone()
    {
        var world = await OpenWorldAsync();
        var request = world.Request(DateTime.UtcNow);

        await DeployAsync(request);
        (await AccountsAsync(world.Member, world.Coach)).Should().Be(0);

        var (member, coach) = (await AddMemberAsync(world.Gym, world.Member), await AddCoachAsync(world.Gym, world.Coach));
        await DeployAsync(request);
        (await AccountsAsync(member, coach)).Should().Be(2);
    }

    [Fact]
    public async Task Nothing_happens_unless_exactly_one_member_and_one_coach_fit()
    {
        var world = await OpenWorldAsync();

        (await StartOverAsync(Request(world.Member, Person.New()))).Should().BeFalse();
        (await StartOverAsync(Request(Person.New(), world.Coach))).Should().BeFalse();
        (await StartOverAsync(Request(world.Coach, world.Member))).Should().BeFalse("each is asked for in the other's role");
        (await StartOverAsync(world.Request(DateTime.UtcNow.AddDays(-1)))).Should().BeFalse("they joined after it was asked");
        await SqlAsync($"INSERT [identity].owners (Id, UserId, CompanyName, BillingEmail, CreatedAt) VALUES (NEWID(), '{world.Coach.Id}', 'x', 'x@test.local', SYSUTCDATETIME())");
        (await StartOverAsync(world.Request())).Should().BeFalse("an account that owns a gym is never deleted here");

        (await AccountsAsync(world.Member, world.Coach)).Should().Be(2);
        (await MembersAsync(world.Gym)).Should().HaveCount(3);
    }

    [Fact]
    public async Task When_the_copy_before_it_fails_nothing_is_deleted()
    {
        var world = await OpenWorldAsync();
        var backup = Substitute.For<IDatabaseBackup>();
        backup.KeepAsync(Arg.Any<string>(), Arg.Any<CancellationToken>()).ThrowsAsync(new IOException("disk full"));
        await using var server = Factory.WithWebHostBuilder(host => host.ConfigureTestServices(services => services.AddSingleton(backup)));
        await HardTenancyWebAppFactory.PauseSchedulerAsync(server.Services);

        await FluentActions.Invoking(() => StartOverRunner.RunAsync(server.Services, world.Request())).Should().ThrowAsync<IOException>();

        (await AccountsAsync(world.Member, world.Coach)).Should().Be(2);
        (await MembersAsync(world.Gym)).Should().HaveCount(3);
    }

    [Fact]
    public async Task When_it_breaks_half_way_everything_is_still_there_and_the_next_start_finishes_it()
    {
        var world = await OpenWorldAsync();
        var request = world.Request();
        await using (await BrokenTable.TakeAsync(SqlAsync, $"{world.Gym.SchemaPrefix}_gamification", "trainer_ratings"))
            await FluentActions.Invoking(() => StartOverAsync(request)).Should().ThrowAsync<SqlException>();

        (await AccountsAsync(world.Member, world.Coach)).Should().Be(2);
        (await CountAsync($"SELECT COUNT(*) FROM [{world.Gym.SchemaPrefix}_billing].session_packages")).Should().Be(3);

        (await StartOverAsync(request)).Should().BeTrue();
        (await AccountsAsync(world.Member, world.Coach)).Should().Be(0);
    }

    [Fact]
    public async Task A_phone_still_signed_in_as_one_of_them_is_refused_at_once()
    {
        var world = await OpenWorldAsync();
        var phone = CoachClient(world.Gym, world.Coach);
        (await phone.GetAsync("api/v1/billing/packages/my-clients")).StatusCode.Should().Be(HttpStatusCode.OK);

        await StartOverAsync(world.Request());

        (await phone.GetAsync("api/v1/billing/packages/my-clients")).StatusCode.Should().Be(HttpStatusCode.Unauthorized);
    }

    [Fact]
    public async Task What_was_done_is_written_down_table_by_table_without_a_name()
    {
        var world = await OpenWorldAsync();
        var request = world.Request();

        await StartOverAsync(request);

        var note = (string)(await SqlAsync($"SELECT [Value] FROM [identity].platform_settings WHERE [Key] = '{request.Key}'"))!;
        note.Should().Contain("\"identity.users\":2").And.Contain("\"billing.session_packages\":2");
        note.Should().NotContain(world.Member.Email).And.NotContain(world.Coach.Id.ToString());
        (await CountAsync($"SELECT COUNT(*) FROM msdb.dbo.backupmediafamily WHERE physical_device_name LIKE '%/kept-{request.Key}.bak'")).Should().Be(1);
    }
}
