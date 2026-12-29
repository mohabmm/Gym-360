using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Modules.Gyms.Domain.Enums;
using GymApp.Modules.Gyms.Infrastructure.Data;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.Enums;
using GymApp.Modules.Scheduling.Domain.ValueObjects;
using GymApp.Modules.Scheduling.Infrastructure.Persistence;
using GymApp.Tests.Integration.Abstractions;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.Pt;

/// <summary>A member with 3 paid sessions left deletes the account from the app.</summary>
public sealed class DeletedAccountTests : BaseIntegrationTest
{
    private readonly Guid _coachId = Guid.NewGuid();
    private Guid _memberId;
    private readonly Guid _deskId = Guid.NewGuid();

    public DeletedAccountTests(IntegrationTestWebAppFactory factory)
        : base(factory) { }

    [Fact]
    public async Task The_coach_can_record_no_more_sessions_and_the_desk_is_told_what_was_left()
    {
        var gymId = await PtTestGym.RegisterAsync(Factory.Services, Guid.NewGuid());
        await JoinAsync(gymId);
        await OpenThreeSessionsAsync(gymId);
        var coach = CreateTrainerClient(_coachId, gymId);

        await CreateTraineeClient(_memberId, gymId).DeleteAsync("api/v1/identity/account").ShouldBeAsync(HttpStatusCode.NoContent);

        var recorded = await coach.PostAsJsonAsync("api/v1/scheduling/sessions/quick-log", new { memberId = _memberId });
        recorded.IsSuccessStatusCode.Should().BeFalse("the account is gone");
        (await PtTestGym.DataAsync(coach, "api/v1/billing/packages/my-clients")).GetArrayLength().Should().Be(0);
        (await DeskHearsAsync(gymId)).Should().Contain("3 حصص");
    }

    // Marking the sessions as "changed by somebody else meanwhile" broke this: the account was gone and the booking stayed.
    [Fact]
    public async Task A_booked_session_is_cancelled_with_the_account_and_the_hour_is_free()
    {
        var gymId = await PtTestGym.RegisterAsync(Factory.Services, Guid.NewGuid());
        await JoinAsync(gymId);
        var booked = Session.Create(new SessionParticipants(gymId, _coachId, _memberId),
            new SessionSchedule(DateOnly.FromDateTime(DateTime.UtcNow).AddDays(3), new TimeOnly(10, 0), 60), SessionType.PersonalTraining);
        GetService<SchedulingDbContext>().Add(booked);
        await GetService<SchedulingDbContext>().SaveChangesAsync();

        await CreateTraineeClient(_memberId, gymId).DeleteAsync("api/v1/identity/account").ShouldBeAsync(HttpStatusCode.NoContent);

        var now = await GetService<SchedulingDbContext>().Sessions.AsNoTracking().SingleAsync(s => s.Id == booked.Id);
        now.Status.Should().BeOneOf(SessionStatus.CancelledByMember, SessionStatus.CancelledByTrainer);
    }

    private async Task OpenThreeSessionsAsync(Guid gymId)
    {
        using var scope = Factory.Services.CreateScope();
        var gyms = scope.ServiceProvider.GetRequiredService<GymsDbContext>();
        gyms.StaffRoles.Add(StaffRole.Create(gymId, _deskId, StaffRoleType.Receptionist));
        await gyms.SaveChangesAsync();

        var response = await CreateStaffClient(_deskId, gymId).PostAsJsonAsync("api/v1/billing/packages/quick-assign", new
        {
            gymId,
            trainerId = _coachId,
            memberId = _memberId,
            sessionCount = 3,
            assignedBy = _deskId,
            totalPrice = 1050m,
            paymentMethod = "Cash",
        });
        response.IsSuccessStatusCode.Should().BeTrue(await response.Content.ReadAsStringAsync());
    }

    private async Task JoinAsync(Guid gymId)
    {
        var member = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainee,
            user => user.LinkToGym(new() { GymId = gymId, Role = UserRole.Trainee, MemberNumber = "0007" }));
        _memberId = member.Id;
        await PtTestGym.AddMemberAsync(Factory.Services, gymId, _memberId);
    }

    private async Task<string> DeskHearsAsync(Guid gymId)
    {
        var desk = CreateStaffClient(_deskId, gymId);
        for (var tries = 0; tries < 30; tries++)
        {
            var inbox = await PtTestGym.DataAsync(desk, "api/v1/communication/notifications?page=1&pageSize=100");
            var items = inbox.ValueKind == JsonValueKind.Array ? inbox : inbox.GetProperty("items");
            var told = items.EnumerateArray().FirstOrDefault(IsAboutTheAccount);
            if (told.ValueKind != JsonValueKind.Undefined)
                return told.GetProperty("body").GetString()!;
            await Task.Delay(TimeSpan.FromSeconds(2));
        }

        return string.Empty;
    }

    private static bool IsAboutTheAccount(JsonElement notice) =>
        notice.GetProperty("data").TryGetProperty("type", out var type) && type.GetString() == "account_deleted";
}
