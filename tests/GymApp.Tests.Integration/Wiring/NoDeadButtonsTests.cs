using System.Text.RegularExpressions;
using GymApp.Tests.Integration.Abstractions;
using Microsoft.AspNetCore.Routing;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.Wiring;

/// <summary>Everything the apps and the websites ask the server for exists on the server.</summary>
public sealed class NoDeadButtonsTests : BaseIntegrationTest
{
    /// <summary>
    /// Known and harmless. social-login was written for a sign-in with Google that never came (no screen calls it);
    /// feature-overrides without a gym is asked only once a gym is chosen; imports{} is an address put together from parts.
    /// </summary>
    private static readonly string[] NobodyCallsThem =
        ["/api/v1/identity/social-login", "/api/v1/admin/feature-overrides", "/api/v1/gyms/{}/imports{}"];

    public NoDeadButtonsTests(IntegrationTestWebAppFactory factory) : base(factory) { }

    private sealed record ServerAddress(string Method, Regex Path);

    private List<ServerAddress> ServerAddresses() =>
        (from endpoint in GetService<EndpointDataSource>().Endpoints.OfType<RouteEndpoint>()
         from method in endpoint.Metadata.GetMetadata<HttpMethodMetadata>()?.HttpMethods ?? []
         select new ServerAddress(method, PathOf(endpoint.RoutePattern.RawText!.Trim('/')))).ToList();

    /// <summary>An {id} takes an id of the app or, where any word will do, a word.</summary>
    private static Regex PathOf(string route) => new("^/" + Regex.Replace(route, @"/?\{[^}]+\}", part =>
    {
        var value = part.Value.Contains(":guid") || part.Value.Contains(":int") ? @"\{\}" : "[^/]+";
        return part.Value.EndsWith("?}") ? $"(?:/{value})?" : $"/{value}";
    }) + "$", RegexOptions.IgnoreCase);

    private static bool Answers(ServerAddress address, ClientCall call) =>
        (call.Method.Length == 0 || call.Method == address.Method) && address.Path.IsMatch(call.Path);

    private void AssertAnswered(IReadOnlyList<ClientCall> calls, int atLeast)
    {
        var server = ServerAddresses();

        calls.Count(call => call.Method.Length > 0).Should().BeGreaterThan(atLeast, "otherwise the reading of the source no longer works");
        calls.Where(call => !NobodyCallsThem.Contains(call.Path) && !server.Any(address => Answers(address, call)))
            .Select(call => call.ToString()).Distinct()
            .Should().BeEmpty("a person who presses that button gets an error");
    }

    [Fact]
    public void Every_address_the_phone_apps_call_exists() => AssertAnswered(ClientAddresses.OfThePhones(), 250);

    [Fact]
    public void Every_address_the_websites_call_exists() => AssertAnswered(ClientAddresses.OfTheWebsites(), 100);
}
