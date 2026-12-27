using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Common.Application.Tenancy;
using GymApp.Common.Infrastructure.Authentication;
using GymApp.Tests.Integration.Abstractions;
using Microsoft.Data.SqlClient;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.HardTenancy;

/// <summary>Opens gyms and signs people in as the product does, on a server that keeps every gym's data apart.</summary>
[Collection(nameof(HardTenancyCollection))]
public abstract class HardTenancyTest
{
    protected HardTenancyTest(HardTenancyWebAppFactory factory) => Factory = factory;

    protected HardTenancyWebAppFactory Factory { get; }

    protected sealed record NewGym(string Name)
    {
        public Guid OwnerId { get; init; } = Guid.NewGuid();
        public bool AutoApprove { get; init; } = true;
    }

    protected Task<GymRegistration> OpenGymAsync(string name = "Hard Gym", Guid? ownerUserId = null) =>
        OpenGymAsync(new NewGym(name) { OwnerId = ownerUserId ?? Guid.NewGuid() });

    /// <summary>A platform admin registers the gym; its subscription arrives with the next outbox run.</summary>
    protected async Task<GymRegistration> OpenGymAsync(NewGym gym)
    {
        var response = await AdminClient().PostAsJsonAsync("api/v1/gyms", new
        {
            ownerId = gym.OwnerId,
            name = gym.Name,
            autoApprove = gym.AutoApprove,
            address = new { street = "Street 90", city = "New Cairo", state = "Cairo", country = "Egypt", zipCode = "11835" },
            contact = new { email = "gym@test.com", phone = "+201234567890" },
        });
        var gymId = (await DataAsync(response)).GetGuid();

        using var scope = Factory.Services.CreateScope();
        return (await scope.ServiceProvider.GetRequiredService<IGymRegistry>().FindAsync(gymId))!;
    }

    protected HttpClient AdminClient() =>
        ClientFor(new AccessTokenClaims(Guid.NewGuid(), "admin@test.com", "admin")
        {
            AdminRole = "super_admin",
            PrincipalType = "PlatformAdmin",
        });

    /// <summary>Desk staff signed in to one gym: the token names the gym and its tables.</summary>
    protected HttpClient StaffClient(GymRegistration gym) =>
        ClientFor(new AccessTokenClaims(Guid.NewGuid(), "staff@test.com", "gym_staff")
        {
            GymId = gym.GymId,
            SchemaPrefix = gym.SchemaPrefix,
            StaffRole = "staff",
            PrincipalType = "GymStaff",
        });

    /// <summary>An owner who has signed in and has not picked a gym yet.</summary>
    protected HttpClient OwnerClient(Guid ownerUserId, Guid? ownerId = null) =>
        ClientFor(new AccessTokenClaims(ownerUserId, "owner@test.com", "gym_owner")
        {
            StaffRole = "owner",
            PrincipalType = "Owner",
            OwnerId = ownerId,
        });

    protected HttpClient ClientFor(AccessTokenClaims claims)
    {
        using var scope = Factory.Services.CreateScope();
        var token = scope.ServiceProvider.GetRequiredService<IJwtTokenService>().GenerateAccessToken(claims);
        var client = Factory.CreateClient();
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", token);
        return client;
    }

    protected static async Task<JsonElement> DataAsync(HttpResponseMessage response)
    {
        var body = await response.Content.ReadAsStringAsync();
        response.IsSuccessStatusCode.Should().BeTrue($"{response.RequestMessage!.RequestUri} → {(int)response.StatusCode} {body}");
        return JsonDocument.Parse(body).RootElement.GetProperty("data").Clone();
    }

    protected static async Task<JsonElement> GetDataAsync(HttpClient client, string url) =>
        await DataAsync(await client.GetAsync(url));

    protected Task RunJobAsync(string jobName) => BackgroundJob.RunAsync(Factory.Services, jobName);

    protected async Task ExecuteSqlAsync(string sql)
    {
        await using var connection = new SqlConnection(Factory.ConnectionString);
        await connection.OpenAsync();
        await using var command = new SqlCommand(sql, connection);
        await command.ExecuteNonQueryAsync();
    }

    protected async Task<object?> ScalarAsync(string sql)
    {
        await using var connection = new SqlConnection(Factory.ConnectionString);
        await connection.OpenAsync();
        await using var command = new SqlCommand(sql, connection);
        return await command.ExecuteScalarAsync();
    }
}
