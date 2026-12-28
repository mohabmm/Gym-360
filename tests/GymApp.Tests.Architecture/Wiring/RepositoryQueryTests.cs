using FluentAssertions;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Billing.Domain.ValueObjects;
using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Gamification.Shared;
using GymApp.Modules.Gyms.Application.Contracts;
using GymApp.Modules.Gyms.Domain.ValueObjects;
using GymApp.Modules.Gyms.Shared;
using GymApp.Modules.Identity.Shared;
using GymApp.Modules.Scheduling.Domain.Enums;
using GymApp.Modules.Scheduling.Domain.Repositories;
using Microsoft.EntityFrameworkCore;

namespace GymApp.Tests.Architecture.Wiring;

/// <summary>
/// Fixes that live in the database queries themselves, where a handler test with a substitute
/// repository cannot see them.
/// </summary>
public class RepositoryQueryTests : BaseTest
{
    private static readonly Guid Gym = Guid.NewGuid();
    private static readonly TimeZoneInfo Cairo = TimeZoneInfo.FindSystemTimeZoneById("Africa/Cairo");

    private readonly FakeSqlServer _server = new();

    // The coach logged a session, the desk reversed it, the coach logged it again right away: the
    // "just logged" lookup answered with the reversed one, so the real session was never recorded.
    [Fact]
    public async Task A_session_the_desk_reversed_is_not_taken_for_the_one_just_logged()
    {
        var sessions = _server.Create<ISessionRepository>(GetAssembly("Scheduling", "Infrastructure"));

        await sessions.FindRecentQuickLogAsync(Guid.NewGuid(), Guid.NewGuid(), DateTime.UtcNow.AddMinutes(-5));

        _server.Queries.Should().ContainSingle()
            .Which.Sql.Should().Contain($"[MemberConfirmation] <> {(int)MemberConfirmationStatus.Reversed}");
    }

    // The coaches page read the clients of one coach at a time, and the gym's member list again for each.
    [Fact]
    public async Task How_many_clients_every_coach_has_is_one_question_however_many_coaches_there_are()
    {
        var (mona, ali, left) = (Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid());
        var (busy, quiet) = (Guid.NewGuid(), Guid.NewGuid());
        _server.RowsFor = _ => new[] { (busy, mona), (busy, ali), (quiet, mona), (quiet, left) }
            .Select(p => new Dictionary<string, object> { ["TrainerId"] = p.Item1, ["MemberId"] = p.Item2 });
        var gym = Substitute.For<IGymMembershipChecker>();
        gym.GetMemberIdsAsync(Gym, Arg.Any<CancellationToken>()).Returns(new[] { mona, ali });
        var clients = _server.Create<ITrainerAssignmentLookup>(GetAssembly("Billing", "Infrastructure"), gym);

        var counts = await clients.CountClientsByTrainerAsync(Gym);

        counts.Should().BeEquivalentTo(new Dictionary<Guid, int> { [busy] = 2, [quiet] = 1 }, "a member who left is nobody's client");
        _server.Queries.Should().ContainSingle();
    }

    // The desk reversed a session but the coach's earnings for it stayed.
    [Fact]
    public async Task Reversing_a_session_deletes_the_earnings_recorded_for_it()
    {
        var session = new PackageSessionRef(Gym, Guid.NewGuid());
        _server.RowsFor = _ => [EarningsRow(session)];
        var earnings = _server.Create<ITrainerEarningsRepository>(GetAssembly("Billing", "Infrastructure"));

        await earnings.RemoveForSessionAsync(session);

        _server.Queries.Should().ContainSingle()
            .Which.Parameters.Should().BeEquivalentTo(new object[] { session.GymId, session.SessionId });
        _server.Context.ChangeTracker.Entries<TrainerEarningsRecord>().Should().ContainSingle()
            .Which.State.Should().Be(EntityState.Deleted);
    }

    // The roster search compared the raw term with one field at a time: first + last name found
    // nobody, and «احمد» did not find «أحمد».
    [Theory]
    [InlineData("أحمد محمد")]
    [InlineData("احمد")]
    [InlineData("٠١٠٠٠٠٠")]
    public async Task The_roster_search_finds_a_member_by_full_name_spelling_variant_or_arabic_digits(string typed)
    {
        var ahmed = Guid.NewGuid();
        var mona = Guid.NewGuid();
        _server.RowsFor = _ =>
        [
            ProfileRow(ahmed, "أحمد", "محمد علي", "+201000000123"),
            ProfileRow(mona, "منى", "عادل", "+201234567890"),
        ];
        var profiles = _server.Create<IUserProfileLookup>(GetAssembly("Identity", "Infrastructure"));

        var found = await profiles.FilterProfileIdsAsync([ahmed, mona], typed, status: null);

        found.Should().Equal(ahmed);
    }

    // "Check-ins today / this week / this month" started at UTC midnight, which is 02:00 or 03:00
    // in Cairo, so check-ins after the gym's midnight counted as yesterday's.
    [Fact]
    public async Task Dashboard_check_in_counts_start_at_the_gyms_midnight()
    {
        _server.RowsFor = sql => sql.Contains("[gyms].[gyms]", StringComparison.Ordinal) ? [GymRow()] : [];
        var gyms = _server.Create<IGymQueryService>(
            GetAssembly("Gyms", "Infrastructure"),
            Substitute.For<IUserProfileLookup>(), Substitute.For<ITrainerAssignmentLookup>(), Substitute.For<ITrainerStatsLookup>());

        await gyms.GetAnalyticsAsync(new GymId(Gym));

        var starts = _server.Queries
            .Where(q => q.Sql.Contains("[CheckedInAt] >=", StringComparison.Ordinal))
            .Select(q => TimeZoneInfo.ConvertTimeFromUtc(q.Parameters.OfType<DateTime>().Single(), Cairo))
            .ToList();
        starts.Should().HaveCount(3);
        // 01:00 is the first minute of the one day a year summer time starts.
        starts.Should().OnlyContain(start => start.TimeOfDay == TimeSpan.Zero || Cairo.IsInvalidTime(start.Date));
        starts[1].DayOfWeek.Should().Be(DayOfWeek.Saturday);
        starts[2].Day.Should().Be(1);
    }

    private static Dictionary<string, object> EarningsRow(PackageSessionRef session) => new()
    {
        ["Id"] = Guid.NewGuid(),
        ["GymId"] = session.GymId,
        ["TrainerId"] = Guid.NewGuid(),
        ["SessionId"] = session.SessionId,
        ["MemberId"] = Guid.NewGuid(),
        ["RateApplied"] = 150m,
        ["Currency"] = "EGP",
        ["EarnedAt"] = DateTime.UtcNow,
    };

    private static Dictionary<string, object> ProfileRow(Guid id, string firstName, string lastName, string phone) => new()
    {
        ["Id"] = id,
        ["first_name"] = firstName,
        ["last_name"] = lastName,
        ["email"] = $"{id:N}@example.com",
        ["phone_number"] = phone,
    };

    private static Dictionary<string, object> GymRow()
    {
        var row = new Dictionary<string, object>
        {
            ["Id"] = Gym,
            ["OwnerId"] = Guid.NewGuid(),
            ["Status"] = "Active",
            ["PaymentStatus"] = "Paid",
            ["CreatedAt"] = DateTime.UtcNow,
            ["UpdatedAt"] = DateTime.UtcNow,
        };
        foreach (var list in new[] { "Amenities", "MemberIds", "TrainerIds" })
            row[list] = "[]";
        foreach (var text in new[]
                 {
                     "Name", "GymCode", "Contact_Email", "Contact_Phone",
                     "Address_Street", "Address_City", "Address_State", "Address_Country", "Address_ZipCode",
                 })
            row[text] = "test";
        return row;
    }
}
