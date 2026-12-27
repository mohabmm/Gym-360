using System.Net.Http.Json;
using System.Text.Json;

namespace GymApp.Tests.Integration.Abstractions;

/// <summary>Reads the <c>data</c> of an answer that must have succeeded.</summary>
internal static class ApiJson
{
    public static async Task<JsonElement> DataAsync(this Task<HttpResponseMessage> pending)
    {
        var response = await pending;
        var body = await response.Content.ReadAsStringAsync();
        response.IsSuccessStatusCode.Should().BeTrue($"{response.RequestMessage?.RequestUri} answered {(int)response.StatusCode}: {body}");
        return body.Length == 0 ? default : JsonDocument.Parse(body).RootElement.GetProperty("data");
    }

    public static Task<JsonElement> ReadAsync(this HttpClient client, string url) => client.GetAsync(url).DataAsync();

    public static Task<JsonElement> CreateAsync(this HttpClient client, string url, object body) =>
        client.PostAsJsonAsync(url, body).DataAsync();

    public static List<T> Column<T>(this JsonElement rows, string property) =>
        rows.EnumerateArray().Select(row => row.GetProperty(property).Deserialize<T>()!).ToList();
}
