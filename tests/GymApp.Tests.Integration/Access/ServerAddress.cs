using System.Net.Http.Json;
using System.Text.RegularExpressions;
using Microsoft.AspNetCore.Http.Metadata;
using Microsoft.AspNetCore.Routing;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.Access;

/// <summary>One address of the server, with what it asks for in the link and in the form.</summary>
internal sealed record ServerAddress
{
    public required string Method { get; init; }
    public required string Path { get; init; }
    public required IReadOnlyList<string> Questions { get; init; }
    public required Type? Form { get; init; }

    public override string ToString() => $"{Method} {Path}";

    private bool IsRead => Method == "GET";

    public static List<ServerAddress> AllOf(IServiceProvider server) =>
        (from endpoint in server.GetRequiredService<EndpointDataSource>().Endpoints.OfType<RouteEndpoint>()
         from method in endpoint.Metadata.GetMetadata<HttpMethodMetadata>()?.HttpMethods ?? []
         let handler = endpoint.Metadata.GetMetadata<System.Reflection.MethodInfo>()
         select new ServerAddress
         {
             Method = method,
             Path = "/" + endpoint.RoutePattern.RawText!.Trim('/'),
             Questions = handler?.GetParameters().Select(p => p.Name!).ToList() ?? [],
             Form = endpoint.Metadata.GetMetadata<IAcceptsMetadata>()?.RequestType,
         })
        .Where(address => address.Path.StartsWith("/api/v1"))
        .OrderBy(address => address.Path, StringComparer.Ordinal).ThenBy(address => address.Method, StringComparer.Ordinal).ToList();

    /// <summary>What the server says to this person about the gym's first member; * = the answer names the member.</summary>
    public async Task<string> AskAsync(HttpClient person, BusyGym gym)
    {
        var about = new AnswersAbout(gym);
        var request = new HttpRequestMessage(new HttpMethod(Method), $"{PathAbout(about)}?{LinkQuestions(about)}");
        request.Headers.Add("X-Gym-Id", gym.Id.ToString());
        if (!IsRead)
            request.Content = JsonContent.Create(about.Form(Form));
        using var response = await person.SendAsync(request);
        return $"{(int)response.StatusCode}{(IsRead && await NamesTheMemberAsync(response, gym) ? "*" : "")}";
    }

    private string PathAbout(AnswersAbout about)
    {
        // What the platform does to a whole gym (close it, switch its plan) is asked about a gym that is not
        // there, and taking a member or a coach off the list about somebody who is not on it: the rest needs both.
        var isAboutTheGymItself = !IsRead && Path.Contains("/admin/");
        Guid? Known(string name) => isAboutTheGymItself || TakesOffTheList(name) ? null : about.IdOf(name);

        return Regex.Replace(Path, @"\{(?<name>\w+)[^{}]*(\{[^}]*\}[^{}]*)*\}",
            part => Known(part.Groups["name"].Value) is { } id ? id.ToString() : AnswersAbout.Other(part.Value));
    }

    private bool TakesOffTheList(string name) =>
        (Method == "DELETE" && name == "memberId") || (Path.EndsWith("/reject") && name == "trainerId");

    private string LinkQuestions(AnswersAbout about) => string.Join('&',
        from name in Questions
        where !Path.Contains($"{{{name}")
        let answer = about.InLink(name)
        where answer is not null
        select $"{name}={answer}");

    private static async Task<bool> NamesTheMemberAsync(HttpResponseMessage response, BusyGym gym)
    {
        var answer = await response.Content.ReadAsStringAsync();
        return response.IsSuccessStatusCode && (answer.Contains(gym.Member.ToString()) || answer.Contains(gym.MemberPhone.TrimStart('+')));
    }
}
