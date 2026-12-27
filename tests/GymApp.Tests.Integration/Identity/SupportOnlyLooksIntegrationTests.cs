using System.Net;
using System.Net.Http.Json;
using System.Text.RegularExpressions;
using GymApp.Tests.Integration.Abstractions;
using Microsoft.AspNetCore.Routing;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.Identity;

/// <summary>
/// Support and analyst accounts look at the whole platform and change none of it (PRODUCT_SPEC 1.5).
/// The changes are read from the running server, so one added later without the rule fails here.
/// </summary>
public sealed class SupportOnlyLooksIntegrationTests : BaseIntegrationTest
{
    public SupportOnlyLooksIntegrationTests(IntegrationTestWebAppFactory factory)
        : base(factory) { }

    /// <summary>What the super admin site does through the owners' addresses.</summary>
    private static readonly string[] SharedWithOwners =
    {
        "api/v1/gyms", "api/v1/gyms/{gymId:guid}", "api/v1/gyms/{gymId:guid}/staff/create", "api/v1/owners/{ownerId:guid}/gyms",
    };

    /// <summary>Their own account: password, sign-in, consent, notices and phone; and problem reports of the app.</summary>
    private static readonly string[] TheirOwn = { "api/v1/identity/", "api/v1/communication/notification", "api/v1/notifications/", "api/v1/observability/" };

    private static bool IsChangeOnThePlatform(string route) => route.StartsWith("api/v1/admin/") || SharedWithOwners.Contains(route);

    private static bool IsChangeOfOthers(string route) =>
        !TheirOwn.Any(route.StartsWith) || route.StartsWith("api/v1/identity/users/");

    private sealed record Change(HttpMethod Method, string Url);

    private IEnumerable<Change> EveryChange(Func<string, bool> chosen) =>
        from endpoint in Factory.Services.GetRequiredService<EndpointDataSource>().Endpoints.OfType<RouteEndpoint>()
        let route = endpoint.RoutePattern.RawText!.TrimStart('/')
        where route.StartsWith("api/v1/") && chosen(route)
        from method in endpoint.Metadata.GetMetadata<HttpMethodMetadata>()!.HttpMethods
        where method != "GET"
        select new Change(new HttpMethod(method), Filled(route));

    /// <summary>The address with an id nobody has in every gap.</summary>
    private static string Filled(string route) =>
        Regex.Replace(route.Replace("{scope}", "global"), @"\{[^}]+\}", _ => Guid.NewGuid().ToString());

    private async Task<Dictionary<string, HttpStatusCode>> TryEveryChangeAsync(string adminRole, Func<string, bool> chosen)
    {
        var client = CreateAuthenticatedClient(new TestPrincipal("admin") { AdminRole = adminRole });
        var answers = new Dictionary<string, HttpStatusCode>();
        foreach (var change in EveryChange(chosen))
        {
            var request = new HttpRequestMessage(change.Method, change.Url) { Content = JsonContent.Create(new { }) };
            answers[$"{change.Method} {change.Url}"] = (await client.SendAsync(request)).StatusCode;
        }

        answers.Should().HaveCountGreaterThan(25);
        return answers;
    }

    [Theory]
    [InlineData("support")]
    [InlineData("analyst")]
    public async Task Support_and_analysts_change_nothing(string adminRole)
    {
        var answers = await TryEveryChangeAsync(adminRole, IsChangeOfOthers);

        answers.Where(a => a.Value != HttpStatusCode.Forbidden).Should().BeEmpty();
        await CreateAuthenticatedClient(new TestPrincipal("admin") { AdminRole = adminRole })
            .GetAsync("api/v1/admin/plans").ShouldBeAsync(HttpStatusCode.OK);
        await CreateAuthenticatedClient(new TestPrincipal("admin") { AdminRole = adminRole })
            .PutAsync("api/v1/communication/notifications/read-all", null).ShouldBeAsync(HttpStatusCode.NoContent);
    }

    [Fact]
    public async Task The_super_admin_is_refused_nothing()
    {
        var answers = await TryEveryChangeAsync("super_admin", IsChangeOnThePlatform);

        answers.Where(a => a.Value is HttpStatusCode.Forbidden or HttpStatusCode.Unauthorized).Should().BeEmpty();
    }
}
