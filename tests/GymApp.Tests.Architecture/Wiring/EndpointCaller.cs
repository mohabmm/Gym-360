using System.Reflection;
using System.Security.Claims;
using GymApp.Common.Application.Media;
using GymApp.Common.Presentation;
using MediatR;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Http.Features;
using Microsoft.AspNetCore.Routing;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Architecture.Wiring;

/// <summary>
/// Runs a module's real endpoints without a server or a database: maps the named endpoint classes,
/// picks one endpoint by its route and calls it. Whatever the endpoint sends to the application layer goes to
/// <see cref="Sender"/>, so a test can see what a caller's request really turns into.
/// </summary>
internal sealed class EndpointCaller
{
    private readonly WebApplication _app;

    public EndpointCaller(Assembly presentation, params string[] endpointClasses)
    {
        var builder = WebApplication.CreateSlimBuilder();
        builder.Services.AddSingleton(Sender);
        builder.Services.AddSingleton(Substitute.For<IMediaStorage>());
        _app = builder.Build();

        foreach (var type in presentation.GetTypes().Where(t => endpointClasses.Contains(t.Name)))
            ((IEndpoint)Activator.CreateInstance(type, nonPublic: true)!).MapEndpoint(_app);
    }

    public ISender Sender { get; } = Substitute.For<ISender>();

    /// <summary>Calls "METHOD route" as the given caller and returns the status code.</summary>
    public async Task<int> CallAsync(string route, ClaimsPrincipal caller, Action<HttpRequest> request)
    {
        var http = new DefaultHttpContext { RequestServices = _app.Services, User = caller };
        http.Response.Body = new MemoryStream();
        http.Features.Set<IHttpRequestBodyDetectionFeature>(new MayHaveBody());
        request(http.Request);

        await Find(route).RequestDelegate!(http);

        return http.Response.StatusCode;
    }

    /// <summary>The server tells endpoints whether a request may have a body; here it always may.</summary>
    private sealed class MayHaveBody : IHttpRequestBodyDetectionFeature
    {
        public bool CanHaveBody => true;
    }

    private RouteEndpoint Find(string route) =>
        ((IEndpointRouteBuilder)_app).DataSources
            .SelectMany(source => source.Endpoints)
            .OfType<RouteEndpoint>()
            .Single(endpoint => NameOf(endpoint) == route);

    private static string NameOf(RouteEndpoint endpoint) =>
        $"{endpoint.Metadata.GetMetadata<IHttpMethodMetadata>()?.HttpMethods[0]} {endpoint.RoutePattern.RawText}";
}
