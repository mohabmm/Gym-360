using System.Net;
using System.Text;
using FluentAssertions;
using GymApp.Common.Application.Speech;
using GymApp.Common.Infrastructure.Speech;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging.Abstractions;
using Xunit;

namespace GymApp.Tests.Integration.Speech;

/// <summary>
/// The voice session report sends its audio to a speech-to-text server. A self-hosted Whisper
/// server has no OpenAI model, so asking it for the OpenAI default fails every report; these
/// tests pin which model is asked for and that a working answer becomes the report text.
/// </summary>
public sealed class OpenAiSpeechTranscriberTests
{
    private const string SelfHostedUrl = "http://gymapp-speech:8000/v1";

    [Theory]
    [InlineData(null, true, OpenAiSpeechTranscriber.SelfHostedDefaultModel)]
    [InlineData("", true, OpenAiSpeechTranscriber.SelfHostedDefaultModel)]
    [InlineData("gpt-4o-transcribe", true, OpenAiSpeechTranscriber.SelfHostedDefaultModel)]
    [InlineData("Systran/faster-whisper-small", true, "Systran/faster-whisper-small")]
    [InlineData(null, false, "gpt-4o-transcribe")]
    [InlineData("whisper-1", false, "whisper-1")]
    public void Picks_the_model_the_server_has(string? configured, bool selfHosted, string expected) =>
        OpenAiSpeechTranscriber.ResolveModel(configured, selfHosted).Should().Be(expected);

    [Fact]
    public async Task Self_hosted_without_a_model_asks_for_the_preloaded_one_and_returns_the_text()
    {
        var handler = new RecordingHandler(HttpStatusCode.OK, """{"text":" تمرين سكوات ٣ مجموعات "}""");
        var transcriber = Create(handler, new() { ["Speech:OpenAI:BaseUrl"] = SelfHostedUrl });

        var result = await transcriber.TranscribeAsync(Audio());

        result.IsSuccess.Should().BeTrue();
        result.Value.Should().Be("تمرين سكوات ٣ مجموعات");
        handler.RequestUri.Should().Be($"{SelfHostedUrl}/audio/transcriptions");
        handler.Body.Should().Contain(OpenAiSpeechTranscriber.SelfHostedDefaultModel);
        handler.Body.Should().NotContain("gpt-4o-transcribe");
        handler.HadAuthorization.Should().BeFalse();
    }

    [Fact]
    public async Task An_arabic_report_is_sent_as_arabic_with_the_gym_terms_hint()
    {
        var handler = new RecordingHandler(HttpStatusCode.OK, """{"text":"3 في 10 بنش بريس"}""");
        var transcriber = Create(handler, new() { ["Speech:OpenAI:BaseUrl"] = SelfHostedUrl });

        await transcriber.TranscribeAsync(Audio());

        handler.Body.Should().Contain(OpenAiSpeechTranscriber.ArabicHint);
        OpenAiSpeechTranscriber.ArabicHint.Should().Contain("3 في 10 بنش بريس").And.Contain("لات بول داون");
    }

    [Fact]
    public async Task A_refusal_from_the_server_fails_the_report_text()
    {
        var handler = new RecordingHandler(HttpStatusCode.NotFound, """{"detail":"Model not found"}""");
        var transcriber = Create(handler, new() { ["Speech:OpenAI:BaseUrl"] = SelfHostedUrl });

        var result = await transcriber.TranscribeAsync(Audio());

        result.IsFailure.Should().BeTrue();
    }

    private static SpeechAudio Audio() => new(new byte[] { 1, 2, 3 }, "audio/mp4", "report.m4a", "ar");

    private static OpenAiSpeechTranscriber Create(RecordingHandler handler, Dictionary<string, string?> settings) =>
        new(
            new HttpClient(handler),
            new ConfigurationBuilder().AddInMemoryCollection(settings).Build(),
            NullLogger<OpenAiSpeechTranscriber>.Instance);

    private sealed class RecordingHandler(HttpStatusCode status, string response) : HttpMessageHandler
    {
        public string? RequestUri { get; private set; }
        public string Body { get; private set; } = string.Empty;
        public bool HadAuthorization { get; private set; }

        protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken)
        {
            RequestUri = request.RequestUri?.ToString();
            HadAuthorization = request.Headers.Authorization is not null;
            Body = request.Content is null ? string.Empty : await request.Content.ReadAsStringAsync(cancellationToken);
            return new HttpResponseMessage(status) { Content = new StringContent(response, Encoding.UTF8, "application/json") };
        }
    }
}
