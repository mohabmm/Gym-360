using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Common.Application.Tenancy;
using GymApp.Common.Infrastructure.Tenancy.Provisioning;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.HardTenancy;

/// <summary>
/// A gym's plan and what the platform says about its payments. Gyms pay the founder outside the system,
/// so nothing here may call a gym late, or close it for good, on its own.
/// </summary>
public sealed class WhatAGymPaysForGym360Tests : HardTenancyTest
{
    public WhatAGymPaysForGym360Tests(HardTenancyWebAppFactory factory)
        : base(factory) { }

    private Task<JsonElement> SubscriptionAsync(GymRegistration gym) =>
        GetDataAsync(AdminClient(), $"api/v1/admin/gyms/{gym.GymId}/subscription");

    private async Task<string> StateAsync(GymRegistration gym)
    {
        var found = await GetDataAsync(AdminClient(), $"api/v1/gyms/{gym.GymId}");
        return $"{found.GetProperty("status").GetString()}, {found.GetProperty("paymentStatus").GetString()}";
    }

    private async Task MoveToAsync(GymRegistration gym, string planCode)
    {
        var plan = (await GetDataAsync(AdminClient(), "api/v1/admin/plans")).EnumerateArray()
            .Single(p => p.GetProperty("code").GetString() == planCode).GetProperty("id").GetGuid();
        (await AdminClient().PutAsJsonAsync($"api/v1/admin/gyms/{gym.GymId}/subscription/plan", new { planId = plan, reason = "Agreed" })).EnsureSuccessStatusCode();
    }

    // Right after "Create gym" the page said there is no subscription, and a plan picked then was put
    // back on Pro a few seconds later without a word.
    [Fact]
    public async Task The_plan_picked_right_after_a_gym_is_created_is_the_plan_it_keeps()
    {
        var gym = await OpenGymAsync("Small Gym");
        (await SubscriptionAsync(gym)).GetProperty("planName").GetString().Should().Be("Pro");

        await MoveToAsync(gym, "free");
        await RunJobAsync("ProcessOutboxMessagesJob");

        (await SubscriptionAsync(gym)).GetProperty("planName").GetString().Should().Be("Free");
    }

    // Every gym was given a payment date it never agreed to, and nothing could record that it paid.
    [Fact]
    public async Task A_gym_nobody_set_a_payment_date_for_is_never_called_late()
    {
        var gym = await OpenGymAsync("Pilot Gym");

        var subscription = await SubscriptionAsync(gym);

        subscription.GetProperty("nextPaymentDue").ValueKind.Should().Be(JsonValueKind.Null);
        subscription.GetProperty("lastPaymentAt").ValueKind.Should().Be(JsonValueKind.Null, "nothing was paid yet");
    }

    [Fact]
    public async Task A_gym_already_called_late_over_a_made_up_date_is_put_right_after_the_next_start()
    {
        var gym = await OpenGymAsync("Older Gym");
        await SqlAsync($"""
            UPDATE [{gym.SchemaPrefix}_billing].gym_subscriptions
            SET LastPaymentAt = '2026-10-01', NextPaymentDue = '2026-11-01', PaymentStatus = 'Paid';
            UPDATE [{gym.SchemaPrefix}_gyms].gyms SET PaymentStatus = 'Overdue';
            """);
        (await StateAsync(gym)).Should().Be("Active, Overdue");

        using (var scope = Factory.Services.CreateScope())
            await scope.ServiceProvider.GetRequiredService<IGymProvisioningService>().RehydrateBillingAsync(gym);
        await RunJobAsync("ProcessGymSubscriptionStatusJob");

        (await StateAsync(gym)).Should().Be("Active, Paid");
    }

    // After a month of suspension the gym turned "Terminated", and the button to bring it back failed for good.
    [Fact]
    public async Task A_gym_suspended_for_over_a_month_can_still_be_brought_back()
    {
        var gym = await OpenGymAsync("Summer Break");
        (await AdminClient().PostAsJsonAsync($"api/v1/admin/gyms/{gym.GymId}/suspend", new { reason = "Closed for the summer" })).EnsureSuccessStatusCode();
        await SqlAsync($"UPDATE [{gym.SchemaPrefix}_gyms].gyms SET SuspendedAt = '2026-09-01'");
        await RunJobAsync("ProcessGymSubscriptionStatusJob");

        (await AdminClient().PostAsJsonAsync($"api/v1/admin/gyms/{gym.GymId}/reactivate", new { })).EnsureSuccessStatusCode();

        (await StateAsync(gym)).Should().Be("Active, Paid");
    }
}
