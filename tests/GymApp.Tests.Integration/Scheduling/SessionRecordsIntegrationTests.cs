using System.Net;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.ValueObjects;
using GymApp.Modules.Billing.Infrastructure.Data;
using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Modules.Gyms.Domain.Enums;
using GymApp.Modules.Gyms.Domain.ValueObjects;
using GymApp.Modules.Gyms.Infrastructure.Data;
using GymApp.Modules.Scheduling.Application.Contracts;
using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.Enums;
using GymApp.Modules.Scheduling.Domain.ValueObjects;
using GymApp.Modules.Scheduling.Infrastructure.Persistence;
using GymApp.Tests.Integration.Abstractions;
using GymApp.Tests.Integration.Pt;
using Microsoft.EntityFrameworkCore;

namespace GymApp.Tests.Integration.Scheduling;

/// <summary>One session's full page (and who may open it), and what scheduling reads from the gym's packages and rules.</summary>
public sealed class SessionRecordsIntegrationTests : BaseIntegrationTest
{
    private readonly Guid _gym = Guid.NewGuid();
    private readonly Guid _coach = Guid.NewGuid();
    private readonly Guid _member = Guid.NewGuid();

    public SessionRecordsIntegrationTests(IntegrationTestWebAppFactory factory) : base(factory) { }

    private SessionParticipants Pair => new(_gym, _coach, _member);

    private static SessionSchedule At(int inDays, int hour = 18) =>
        new(DateOnly.FromDateTime(DateTime.UtcNow).AddDays(inDays), new TimeOnly(hour, 0), 60);

    private async Task SaveAsync(DbContext context, params object[] records)
    {
        context.AddRange(records);
        await context.SaveChangesAsync();
    }

    private SessionPackage Package(int left, Guid? gym = null) => SessionPackage.Create(new SessionPackageDetails
    {
        GymId = gym ?? _gym,
        TrainerId = _coach,
        MemberId = _member,
        TemplateId = Guid.NewGuid(),
        Name = "Package",
        TotalSessions = 10,
        RemainingSessions = left,
        PricePerSession = Money.Create(1m),
        TotalPrice = Money.Create(10m),
        AssignedBy = Guid.NewGuid(),
    });

    [Fact]
    public async Task The_coach_the_member_and_the_desk_open_a_sessions_page_with_all_that_was_written()
    {
        var session = Session.LogCompleted(Pair, At(-1), "Legs");
        session.LogTrainerSession(new TrainerLogDetails
        {
            ExercisesPerformed = "Squat", ClientEffortRating = 4, AttendanceConfirmed = true, NextSessionFocus = "Back",
        }).IsSuccess.Should().BeTrue();
        session.LogMemberSession(new MemberLogDetails { Rating = 5, PerceivedExertion = 8, PersonalNotes = "good" }).IsSuccess.Should().BeTrue();
        foreach (var (name, order) in new[] { ("Lunge", 1), ("Squat", 0) })
            session.AddExerciseLog(new ExerciseLogDetails { ExerciseName = name, OrderIndex = order, Sets = 3, Reps = "10" }).IsSuccess.Should().BeTrue();
        await SaveAsync(GetService<SchedulingDbContext>(), session);
        var url = $"api/v1/scheduling/sessions/{session.Id}";

        foreach (var reader in new[] { CreateTrainerClient(_coach), CreateTraineeClient(_member), CreateStaffClient() })
        {
            var page = await PtTestGym.DataAsync(reader, url);
            page.GetProperty("memberId").GetGuid().Should().Be(_member);
            page.GetProperty("trainerLog").GetProperty("nextSessionFocus").GetString().Should().Be("Back");
            page.GetProperty("memberLog").GetProperty("personalNotes").GetString().Should().Be("good");
            page.GetProperty("exerciseLogs").EnumerateArray().Select(e => e.GetProperty("exerciseName").GetString())
                .Should().Equal("Squat", "Lunge");
        }

        foreach (var stranger in new[] { CreateTrainerClient(), CreateTraineeClient() })
            (await stranger.GetAsync(url)).StatusCode.Should().Be(HttpStatusCode.Forbidden);
        (await CreateStaffClient().GetAsync($"api/v1/scheduling/sessions/{Guid.NewGuid()}")).StatusCode.Should().Be(HttpStatusCode.NotFound);
    }

    [Fact]
    public async Task A_session_nobody_wrote_about_yet_opens_without_logs()
    {
        var session = Session.Create(Pair, At(2), SessionType.PersonalTraining);
        await SaveAsync(GetService<SchedulingDbContext>(), session);

        var page = await PtTestGym.DataAsync(CreateTraineeClient(_member), $"api/v1/scheduling/sessions/{session.Id}");

        page.GetProperty("trainerLog").ValueKind.Should().Be(System.Text.Json.JsonValueKind.Null);
        page.GetProperty("memberLog").ValueKind.Should().Be(System.Text.Json.JsonValueKind.Null);
        page.GetProperty("exerciseLogs").GetArrayLength().Should().Be(0);
    }

    [Fact]
    public async Task Sessions_already_booked_are_taken_off_what_a_member_can_still_book()
    {
        var packages = GetService<ISessionPackageService>();
        await GymSeed.WithMembersAsync(Factory.Services, _gym, _member);
        (await packages.GetBookableSessionsAsync(new MemberInGym(_gym, _member))).Should().Be(0);
        var ended = Package(6);
        ended.Expire();
        await SaveAsync(GetService<BillingDbContext>(), Package(2), Package(1), ended, Package(9, gym: Guid.NewGuid()));
        await SaveAsync(GetService<SchedulingDbContext>(),
            Session.Create(Pair, At(1), SessionType.PersonalTraining),
            Session.LogCompleted(Pair, At(-1), notes: null),
            Session.Create(Pair with { MemberId = Guid.NewGuid() }, At(1, 9), SessionType.PersonalTraining));

        (await packages.GetBookableSessionsAsync(new MemberInGym(_gym, _member))).Should().Be(2, "three left, one of them booked");
        (await packages.GetRemainingWithTrainerAsync(new SessionParticipants(_gym, _coach, _member))).Should().Be(3);
        (await packages.GetRemainingWithTrainerAsync(new SessionParticipants(_gym, Guid.NewGuid(), _member))).Should().BeNull();

        await SaveAsync(GetService<SchedulingDbContext>(),
            Enumerable.Range(2, 3).Select(day => (object)Session.Create(Pair, At(day), SessionType.PersonalTraining)).ToArray());
        (await packages.GetBookableSessionsAsync(new MemberInGym(_gym, _member))).Should().Be(0, "never below zero");
    }

    [Fact]
    public async Task A_packages_state_is_read_from_the_package_asked_for()
    {
        var (running, ended) = (Package(5), Package(5));
        ended.Expire();
        await SaveAsync(GetService<BillingDbContext>(), running, ended);
        var packages = GetService<ISessionPackageService>();

        (await packages.GetPackageStatusAsync(running.Id))!.IsExpired.Should().BeFalse();
        (await packages.GetPackageStatusAsync(ended.Id))!.IsExpired.Should().BeTrue();
        (await packages.GetPackageStatusAsync(Guid.NewGuid())).Should().BeNull();
    }

    // The late-cancel hours the owner sets are what decides whether a member loses the session.
    [Fact]
    public async Task The_gyms_own_cancellation_rules_are_used_not_another_gyms()
    {
        var mine = GymSessionPolicy.Create(_gym);
        mine.Update(new SessionPolicyRules
        {
            CancellationWindowHours = 6, NoshowThreshold = 2, NoshowWindowDays = 14, NoshowAction = NoshowAction.FlagOnly,
        }, Guid.NewGuid());
        await SaveAsync(GetService<GymsDbContext>(), GymSessionPolicy.Create(Guid.NewGuid()), mine);
        var rules = GetService<IGymSessionPolicyService>();

        (await rules.GetPolicyAsync(_gym)).Should().Be(new GymSessionPolicyDto(6, 2, 14, "FlagOnly"));
        (await rules.GetPolicyAsync(Guid.NewGuid())).Should().BeNull();
    }
}
