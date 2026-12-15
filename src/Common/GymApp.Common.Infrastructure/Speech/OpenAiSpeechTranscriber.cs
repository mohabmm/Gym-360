using System.Net.Http.Headers;
using System.Text.Json;
using GymApp.Common.Application.Speech;
using GymApp.Common.Domain;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging;

namespace GymApp.Common.Infrastructure.Speech;

/// <summary>
/// Speech to text through an OpenAI-compatible <c>/audio/transcriptions</c> endpoint.
/// Settings: <c>Speech:OpenAI:ApiKey</c> (empty = off), <c>Speech:OpenAI:Model</c>, <c>Speech:OpenAI:BaseUrl</c>.
/// </summary>
public sealed class OpenAiSpeechTranscriber : ISpeechTranscriber
{
    private const string DefaultModel = "gpt-4o-transcribe";
    private const string DefaultBaseUrl = "https://api.openai.com/v1";

    /// <summary>Steers the model to Egyptian colloquial Arabic and gym vocabulary.</summary>
    private const string ArabicHint =
        "تقرير كابتن جيم بالعامية المصرية عن حصة تدريب: تمارين، عدات، أوزان، سكوات، بنش، ديدلفت، كارديو.";

    private readonly HttpClient _http;
    private readonly ILogger<OpenAiSpeechTranscriber> _logger;
    private readonly string? _apiKey;
    private readonly string _model;
    private readonly string _baseUrl;

    public OpenAiSpeechTranscriber(HttpClient http, IConfiguration configuration, ILogger<OpenAiSpeechTranscriber> logger)
    {
        _http = http;
        _logger = logger;
        _apiKey = configuration["Speech:OpenAI:ApiKey"];
        _model = string.IsNullOrWhiteSpace(configuration["Speech:OpenAI:Model"]) ? DefaultModel : configuration["Speech:OpenAI:Model"]!;
        _baseUrl = (string.IsNullOrWhiteSpace(configuration["Speech:OpenAI:BaseUrl"]) ? DefaultBaseUrl : configuration["Speech:OpenAI:BaseUrl"]!).TrimEnd('/');
    }

    public bool IsConfigured => !string.IsNullOrWhiteSpace(_apiKey);

    public async Task<Result<string>> TranscribeAsync(SpeechAudio audio, CancellationToken cancellationToken = default)
    {
        if (!IsConfigured)
            return Result.Failure<string>(SpeechErrors.NotConfigured);

        try
        {
            using var form = new MultipartFormDataContent();
            var file = new ByteArrayContent(audio.Content);
            file.Headers.ContentType = new MediaTypeHeaderValue(audio.ContentType);
            form.Add(file, "file", audio.FileName);
            form.Add(new StringContent(_model), "model");
            form.Add(new StringContent(audio.Language), "language");
            form.Add(new StringContent("json"), "response_format");
            if (audio.Language == "ar")
                form.Add(new StringContent(ArabicHint), "prompt");

            using var request = new HttpRequestMessage(HttpMethod.Post, $"{_baseUrl}/audio/transcriptions") { Content = form };
            request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", _apiKey);

            using var response = await _http.SendAsync(request, cancellationToken);
            if (!response.IsSuccessStatusCode)
            {
                _logger.LogWarning("Speech to text failed with status {Status}", (int)response.StatusCode);
                return Result.Failure<string>(SpeechErrors.Failed);
            }

            await using var body = await response.Content.ReadAsStreamAsync(cancellationToken);
            using var json = await JsonDocument.ParseAsync(body, cancellationToken: cancellationToken);
            var text = json.RootElement.TryGetProperty("text", out var value) ? value.GetString() : null;
            return string.IsNullOrWhiteSpace(text)
                ? Result.Failure<string>(SpeechErrors.Failed)
                : Result.Success(text.Trim());
        }
        catch (Exception ex) when (ex is HttpRequestException or TaskCanceledException or JsonException)
        {
            _logger.LogWarning(ex, "Speech to text call failed");
            return Result.Failure<string>(SpeechErrors.Failed);
        }
    }
}
