using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Modules.Gyms.Domain.Enums;
using GymApp.Modules.Gyms.Infrastructure.Data;
using GymApp.Modules.Identity.IntegrationEvents;
using GymApp.Tests.Integration.Abstractions;
using MediatR;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.Pt;

/// <summary>A member with 3 paid sessions left deletes the account from the app.</summary>
public sealed class DeletedAccountTests : BaseIntegrationTest
{
    private readonly Guid _coachId = Guid.NewGuid();
    private readonly Guid _memberId = Guid.NewGuid();
    private readonly Guid _deskId = Guid.NewGuid();

    public DeletedAccountTests(IntegrationTestWebAppFactory factory)
        : base(factory) { }

    [Fact]
    public async Task The_coach_can_record_no_more_sessions_and_the_desk_is_told_what_was_left()
    {
        var gymId = await PtTestGym.RegisterAsync(Factory.Services, _memberId);
        await OpenThreeSessionsAsync(gymId);
        var coach = CreateTrainerClient(_coachId, gymId);

        await DeleteAccountAsync(gymId);

        var recorded = await coach.PostAsJsonAsync("api/v1/scheduling/sessions/quick-log", new { memberId = _memberId });
        recorded.IsSuccessStatusCode.Should().BeFalse("the account is gone");
        (await PtTestGym.DataAsync(coach, "api/v1/billing/packages/my-clients")).GetArrayLength().Should().Be(0);
        (await DeskHearsAsync(gymId)).Should().Contain("3 حصص");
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

    private async Task DeleteAccountAsync(Guid gymId)
    {
        using var scope = Factory.Services.CreateScope();
        await scope.ServiceProvider.GetRequiredService<IPublisher>()
            .Publish(new AccountDeletionRequestedIntegrationEvent(_memberId, DateTime.UtcNow.AddDays(30), new[] { gymId }));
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
