using System.IdentityModel.Tokens.Jwt;
using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Security.Claims;
using System.Text;
using GymApp.Common.Infrastructure.Authentication;
using GymApp.Tests.Integration.Abstractions;
using Microsoft.Extensions.Diagnostics.HealthChecks;
using Microsoft.Extensions.Options;
using Microsoft.IdentityModel.Tokens;

namespace GymApp.Tests.Integration.Wiring;

/// <summary>What stands between the internet and every address of the server.</summary>
public sealed class FrontDoorTests : BaseIntegrationTest
{
    private const string AnyPrivatePage = "api/v1/identity/me";
    private const string OurWebsite = "http://localhost:3000";

    public FrontDoorTests(IntegrationTestWebAppFactory factory) : base(factory) { }

    /// <summary>A sign-in as a server would write it.</summary>
    private sealed record Ticket
    {
        public required string Issuer { get; init; }
        public required string Audience { get; init; }
        public required string Key { get; init; }
        public TimeSpan Age { get; init; } = TimeSpan.Zero;
    }

    private Ticket OurTicket()
    {
        var us = GetService<IOptions<JwtOptions>>().Value;
        return new Ticket { Issuer = us.Issuer, Audience = us.Audience, Key = us.SecretKey };
    }

    private async Task<HttpStatusCode> EnterWithAsync(Ticket ticket)
    {
        var made = DateTime.UtcNow - ticket.Age;
        var token = new JwtSecurityToken(
            ticket.Issuer, ticket.Audience,
            [new Claim("sub", Guid.NewGuid().ToString()), new Claim("role", "trainee")],
            made.AddMinutes(-1), made.AddMinutes(60),
            new SigningCredentials(new SymmetricSecurityKey(Encoding.UTF8.GetBytes(ticket.Key)), SecurityAlgorithms.HmacSha256));
        using var client = Factory.CreateClient();
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", new JwtSecurityTokenHandler().WriteToken(token));
        return (await client.GetAsync(AnyPrivatePage)).StatusCode;
    }

    [Fact]
    public async Task Only_a_sign_in_of_this_server_that_has_not_run_out_opens_it()
    {
        var ours = OurTicket();
        (await EnterWithAsync(ours)).Should().NotBe(HttpStatusCode.Unauthorized);

        (await EnterWithAsync(ours with { Age = TimeSpan.FromMinutes(61) })).Should().Be(HttpStatusCode.Unauthorized, "it ran out");
        (await EnterWithAsync(ours with { Key = "somebody-elses-secret-key-that-is-long-enough" })).Should().Be(HttpStatusCode.Unauthorized);
        (await EnterWithAsync(ours with { Issuer = "another-server" })).Should().Be(HttpStatusCode.Unauthorized);
        (await EnterWithAsync(ours with { Audience = "another-app" })).Should().Be(HttpStatusCode.Unauthorized);
    }

    private async Task<HttpResponseMessage> FromSiteAsync(string site, HttpMethod method)
    {
        using var request = new HttpRequestMessage(method, AnyPrivatePage);
        request.Headers.Add("Origin", site);
        if (method == HttpMethod.Options)
            request.Headers.Add("Access-Control-Request-Method", "GET");
        return await HttpClient.SendAsync(request);
    }

    // Without this the staff and admin sites load and every button on them fails.
    [Fact]
    public async Task Our_websites_may_call_the_server_and_can_read_a_refusal_and_other_sites_cannot()
    {
        foreach (var method in new[] { HttpMethod.Options, HttpMethod.Get })
        {
            var ours = (await FromSiteAsync(OurWebsite, method)).Headers;
            ours.GetValues("Access-Control-Allow-Origin").Should().Equal(OurWebsite);
            ours.GetValues("Access-Control-Allow-Credentials").Should().Equal("true");

            (await FromSiteAsync("https://somewhere.example", method)).Headers.Contains("Access-Control-Allow-Origin").Should().BeFalse();
        }
    }

    [Theory]
    [InlineData("hubs/chat")]
    [InlineData("hubs/config")]
    public async Task Live_updates_open_with_the_sign_in_in_the_link_and_nothing_else_does(string hub)
    {
        var signIn = CreateAccessToken(new TestPrincipal("trainee") { UserId = Guid.NewGuid() });

        await HttpClient.PostAsync($"{hub}/negotiate?negotiateVersion=1&access_token={signIn}", null).ShouldBeAsync(HttpStatusCode.OK);
        await HttpClient.PostAsync($"{hub}/negotiate?negotiateVersion=1", null).ShouldBeAsync(HttpStatusCode.Unauthorized);
        await HttpClient.GetAsync($"{AnyPrivatePage}?access_token={signIn}").ShouldBeAsync(HttpStatusCode.Unauthorized);
    }

    // The host restarts the server when it is not alive. A restart does not bring the database back.
    [Fact]
    public async Task When_the_database_is_away_the_server_is_not_ready_but_still_alive()
    {
        var checks = GetService<IOptions<HealthCheckServiceOptions>>().Value.Registrations;
        var databaseAway = new HealthCheckRegistration("away", new Away(), failureStatus: null, tags: ["ready"]);
        await HttpClient.GetAsync("health/ready").ShouldBeAsync(HttpStatusCode.OK);

        checks.Add(databaseAway);
        try
        {
            await HttpClient.GetAsync("health/ready").ShouldBeAsync(HttpStatusCode.ServiceUnavailable);
            await HttpClient.GetAsync("health/live").ShouldBeAsync(HttpStatusCode.OK);
        }
        finally
        {
            checks.Remove(databaseAway);
        }
    }

    private sealed class Away : IHealthCheck
    {
        public Task<HealthCheckResult> CheckHealthAsync(HealthCheckContext context, CancellationToken cancellationToken = default) =>
            Task.FromResult(HealthCheckResult.Unhealthy());
    }

    // Everyone arrives through the same proxy, so the server has to look at the address the proxy passes on.
    [Fact]
    public async Task A_phone_stuck_in_a_loop_is_told_to_stop_and_no_other_phone_is()
    {
        for (var i = 0; i < 60; i++)
            (await SendLogFromAsync("41.0.0.1")).Should().Be(HttpStatusCode.OK);

        (await SendLogFromAsync("41.0.0.1")).Should().Be(HttpStatusCode.TooManyRequests);
        (await SendLogFromAsync("41.0.0.2")).Should().Be(HttpStatusCode.OK);
        (await SendLogFromAsync("41.0.0.1", CreateTraineeClient())).Should().Be(HttpStatusCode.OK, "a member on the same Wi-Fi is somebody else");
    }

    private async Task<HttpStatusCode> SendLogFromAsync(string phone, HttpClient? client = null)
    {
        using var request = new HttpRequestMessage(HttpMethod.Post, "api/v1/observability/client-logs");
        request.Content = JsonContent.Create(new { records = Array.Empty<object>() });
        request.Headers.Add("X-Forwarded-For", phone);
        return (await (client ?? HttpClient).SendAsync(request)).StatusCode;
    }
}
