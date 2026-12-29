using System.Net;
using System.Net.Http.Json;
using System.Text.Json;

namespace GymApp.Tests.Integration.Abstractions;

/// <summary>Short forms of "call this URL and look at the answer".</summary>
internal static class ApiCalls
{
    public static async Task<JsonElement> DataAsync(this HttpResponseMessage response, HttpStatusCode expected = HttpStatusCode.OK)
    {
        var body = await response.Content.ReadAsStringAsync();
        response.StatusCode.Should().Be(expected, body);
        return JsonDocument.Parse(body).RootElement.GetProperty("data").Clone();
    }

    public static async Task<JsonElement> GetDataAsync(this HttpClient client, string url) =>
        await (await client.GetAsync(url)).DataAsync();

    public static async Task ShouldBeAsync(this Task<HttpResponseMessage> call, HttpStatusCode expected)
    {
        var response = await call;
        response.StatusCode.Should().Be(expected, await response.Content.ReadAsStringAsync());
    }

    public static async Task<string> ErrorCodeAsync(this Task<HttpResponseMessage> call) => await (await call).ErrorCodeAsync();

    public static async Task<string> ErrorCodeAsync(this HttpResponseMessage response)
    {
        var body = await response.Content.ReadAsStringAsync();
        return JsonDocument.Parse(body).RootElement.GetProperty("errors")[0].GetProperty("code").GetString()!;
    }

    public static Task<HttpResponseMessage> PostAsync(this HttpClient client, string url, object body) =>
        client.PostAsJsonAsync(url, body);

    /// <summary>For work done in the background: asks again until the condition holds or time runs out.</summary>
    public static async Task EventuallyAsync(Func<Task<bool>> condition, string because, int timeoutSeconds = 60)
    {
        var deadline = DateTime.UtcNow.AddSeconds(timeoutSeconds);
        while (DateTime.UtcNow < deadline && !await condition())
            await Task.Delay(TimeSpan.FromMilliseconds(500));

        (await condition()).Should().BeTrue(because);
    }
}
