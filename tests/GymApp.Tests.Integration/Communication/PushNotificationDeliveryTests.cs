using System.IdentityModel.Tokens.Jwt;
using System.Net;
using System.Security.Cryptography;
using System.Text.Json;
using GymApp.Modules.Communication.Application.Contracts;
using GymApp.Modules.Communication.Infrastructure.Services;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging.Abstractions;

namespace GymApp.Tests.Integration.Communication;

/// <summary>
/// The whole way of a push: signing in to Google with the gym's key, then one message per phone.
/// Google is played by <see cref="FakeGoogle"/>.
/// </summary>
public sealed class PushNotificationDeliveryTests
{
    private static readonly Guid Member = Guid.NewGuid();

    private readonly RSA _key = RSA.Create(2048);
    private readonly FakeGoogle _google = new();

    private PushNotificationService Service(string pem, params string[] phones)
    {
        var account = JsonSerializer.Serialize(new { private_key_id = "key-1", private_key = pem, client_email = "push@gym.test" });
        var config = new ConfigurationBuilder().AddInMemoryCollection(new Dictionary<string, string?>
        {
            ["Fcm:IsEnabled"] = "true",
            ["Fcm:ProjectId"] = "gym360-app",
            ["Fcm:ServiceAccountJson"] = account,
        }).Build();
        return new PushNotificationService(new PhonesOfTheMember(phones), config, new HttpClient(_google), NullLogger<PushNotificationService>.Instance);
    }

    private static PushContent Recap => new("ملخص حصتك جاهز", "شوف رفعت كام", new() { ["route"] = "/more/exercise-progress" });

    [Fact]
    public async Task Every_phone_of_the_member_gets_the_message_even_when_one_is_no_longer_there()
    {
        _google.DeadPhone = "old-phone";

        await Service(_key.ExportPkcs8PrivateKeyPem(), "old-phone", "new-phone").SendAsync(Member, Recap);

        _google.Sent.Select(m => m.GetProperty("token").GetString()).Should().BeEquivalentTo("old-phone", "new-phone");
        _google.Sent.Should().OnlyContain(m =>
            m.GetProperty("notification").GetProperty("title").GetString() == "ملخص حصتك جاهز"
            && m.GetProperty("data").GetProperty("route").GetString() == "/more/exercise-progress");
        _google.SentTo.Should().OnlyContain(url => url == "https://fcm.googleapis.com/v1/projects/gym360-app/messages:send");
        _google.SentWith.Should().OnlyContain(auth => auth == "Bearer google-token");
    }

    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public async Task Google_gets_a_sign_in_it_accepts_with_either_kind_of_key_file(bool pkcs8)
    {
        var pem = pkcs8 ? _key.ExportPkcs8PrivateKeyPem() : _key.ExportRSAPrivateKeyPem();

        await Service(pem, "phone").SendAsync(Member, Recap);

        var signIn = new JwtSecurityTokenHandler().ReadJwtToken(_google.SignIns.Single());
        signIn.Issuer.Should().Be("push@gym.test");
        signIn.Audiences.Should().Equal("https://oauth2.googleapis.com/token");
        signIn.Claims.Single(c => c.Type == "scope").Value.Should().Be("https://www.googleapis.com/auth/firebase.messaging");
        signIn.Header.Kid.Should().Be("key-1");
        // Google refuses a sign-in that lasts longer than an hour.
        (signIn.ValidTo - signIn.IssuedAt).Should().BePositive().And.BeLessThanOrEqualTo(TimeSpan.FromHours(1));
        var parts = _google.SignIns.Single().Split('.');
        _key.VerifyData(System.Text.Encoding.ASCII.GetBytes($"{parts[0]}.{parts[1]}"), Base64Url(parts[2]), HashAlgorithmName.SHA256, RSASignaturePadding.Pkcs1)
            .Should().BeTrue();
        _google.Sent.Should().ContainSingle();
    }

    private static byte[] Base64Url(string text) => Microsoft.IdentityModel.Tokens.Base64UrlEncoder.DecodeBytes(text);

    [Fact]
    public async Task One_sign_in_serves_the_next_messages_too()
    {
        var service = Service(_key.ExportPkcs8PrivateKeyPem(), "phone");

        await service.SendAsync(Member, Recap);
        await service.SendAsync(Member, Recap);

        _google.SignIns.Should().ContainSingle();
        _google.Sent.Should().HaveCount(2);
    }

    [Fact]
    public async Task A_member_with_no_phone_costs_no_call_to_google()
    {
        await Service(_key.ExportPkcs8PrivateKeyPem()).SendAsync(Member, Recap);

        _google.SignIns.Should().BeEmpty();
        _google.Sent.Should().BeEmpty();
    }

    private sealed class PhonesOfTheMember(string[] phones) : IFcmTokenStore
    {
        public Task<IReadOnlyList<string>> GetTokensForUserAsync(Guid userId, CancellationToken ct = default) =>
            Task.FromResult<IReadOnlyList<string>>(userId == Member ? phones : []);

        public Task RegisterTokenAsync(Guid userId, string token, string platform, CancellationToken ct = default) => Task.CompletedTask;

        public Task RemoveTokenAsync(Guid userId, string token, CancellationToken ct = default) => Task.CompletedTask;
    }

    private sealed class FakeGoogle : HttpMessageHandler
    {
        public string? DeadPhone { get; set; }
        public List<string> SignIns { get; } = new();
        public List<JsonElement> Sent { get; } = new();
        public List<string> SentTo { get; } = new();
        public List<string?> SentWith { get; } = new();

        protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken)
        {
            var body = await request.Content!.ReadAsStringAsync(cancellationToken);
            if (request.RequestUri!.Host == "oauth2.googleapis.com")
            {
                SignIns.Add(System.Web.HttpUtility.ParseQueryString(body)["assertion"]!);
                return Answer(HttpStatusCode.OK, """{"access_token":"google-token","expires_in":3600,"token_type":"Bearer"}""");
            }

            var message = JsonDocument.Parse(body).RootElement.GetProperty("message");
            Sent.Add(message);
            SentTo.Add(request.RequestUri.ToString());
            SentWith.Add(request.Headers.Authorization?.ToString());
            return message.GetProperty("token").GetString() == DeadPhone
                ? Answer(HttpStatusCode.NotFound, """{"error":{"status":"UNREGISTERED"}}""")
                : Answer(HttpStatusCode.OK, "{}");
        }

        private static HttpResponseMessage Answer(HttpStatusCode status, string json) => new(status) { Content = new StringContent(json) };
    }
}
