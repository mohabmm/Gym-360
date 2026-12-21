using System.Net;
using System.Net.Http.Headers;
using System.Text.Json;
using GymApp.Common.Application.Speech;
using GymApp.Common.Domain;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging;

namespace GymApp.Common.Infrastructure.Speech;

/// <summary>
/// Speech to text through an OpenAI-compatible <c>/audio/transcriptions</c> endpoint: OpenAI itself,
/// or a free self-hosted Whisper server (Speaches / faster-whisper) on our own box.
/// Settings under <c>Speech:OpenAI</c>: <c>BaseUrl</c> (empty = OpenAI), <c>ApiKey</c>, <c>Model</c>.
/// On when an API key is set, or when <c>BaseUrl</c> points at a self-hosted server (key optional).
/// </summary>
public sealed class OpenAiSpeechTranscriber : ISpeechTranscriber
{
    private const string DefaultModel = "gpt-4o-transcribe";
    private const string DefaultBaseUrl = "https://api.openai.com/v1";

    /// <summary>The model the gymapp-speech container serves when SPEECH_MODEL is unset; downloaded on first use.</summary>
    public const string SelfHostedDefaultModel = "deepdml/faster-whisper-large-v3-turbo-ct2";

    /// <summary>
    /// Steers the model to Egyptian colloquial Arabic, gym exercise names said in English, and sets
    /// written as digits ("3 في 10"). Whisper copies the style of this text, so it reads like a real report.
    /// </summary>
    public const string ArabicHint =
        "تقرير كابتن جيم بالعامية المصرية عن حصة تدريب. النهارده عملنا 3 في 10 بنش بريس، 3 في 10 لات بول داون، " +
        "4 في 12 سكوات، 3 في 8 ديدلفت، 3 في 15 شولدر بريس، وعشر دقايق كارديو. المرة الجاية نزود الوزن 2.5 كيلو.";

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
        _baseUrl = (string.IsNullOrWhiteSpace(configuration["Speech:OpenAI:BaseUrl"]) ? DefaultBaseUrl : configuration["Speech:OpenAI:BaseUrl"]!).TrimEnd('/');
        _model = ResolveModel(configuration["Speech:OpenAI:Model"], SelfHosted);
    }

    /// <summary>
    /// The model to ask for. A self-hosted Whisper server has no OpenAI model, so when the model is
    /// left out or still the OpenAI default there, ask for the model our speech container preloads;
    /// otherwise every request fails with "model not found".
    /// </summary>
    public static string ResolveModel(string? configured, bool selfHosted)
    {
        var model = string.IsNullOrWhiteSpace(configured) ? DefaultModel : configured.Trim();
        var openAiOnly = string.Equals(model, DefaultModel, StringComparison.OrdinalIgnoreCase);
        return selfHosted && openAiOnly ? SelfHostedDefaultModel : model;
    }

    private bool HasKey => !string.IsNullOrWhiteSpace(_apiKey);

    private bool SelfHosted => !string.Equals(_baseUrl, DefaultBaseUrl, StringComparison.OrdinalIgnoreCase);

    public bool IsConfigured => HasKey || SelfHosted;

    public async Task<Result<string>> TranscribeAsync(SpeechAudio audio, CancellationToken cancellationToken = default)
    {
        if (!IsConfigured)
            return Result.Failure<string>(SpeechErrors.NotConfigured);

        try
        {
            using var response = await SendTranscriptionAsync(audio, cancellationToken);
            if (!response.IsSuccessStatusCode)
            {
                var reason = await ReadErrorAsync(response, cancellationToken);
                if (!SelfHosted || !IsModelNotInstalled(response.StatusCode, reason))
                    return LogRefusal(response.StatusCode, reason);

                // The self-hosted server has not downloaded the model yet (Speaches 0.8.x has no
                // preload). Ask it to download the model once, then try the report again.
                if (!await DownloadModelAsync(cancellationToken))
                    return LogRefusal(response.StatusCode, reason);

                using var retry = await SendTranscriptionAsync(audio, cancellationToken);
                if (!retry.IsSuccessStatusCode)
                    return LogRefusal(retry.StatusCode, await ReadErrorAsync(retry, cancellationToken));
                return await ReadTextAsync(retry, cancellationToken);
            }

            return await ReadTextAsync(response, cancellationToken);
        }
        catch (Exception ex) when (ex is HttpRequestException or TaskCanceledException or JsonException)
        {
            _logger.LogWarning(ex, "Speech to text call failed");
            return Result.Failure<string>(SpeechErrors.Failed);
        }
    }

    /// <summary>
    /// Speaches answers 404 "Model '...' is not installed locally. You can download the model using
    /// POST /v1/models" when the model is not on disk yet.
    /// </summary>
    public static bool IsModelNotInstalled(HttpStatusCode status, string body) =>
        status == HttpStatusCode.NotFound && body.Contains("not installed", StringComparison.OrdinalIgnoreCase);

    /// <summary>
    /// The self-hosted download route: <c>POST {base}/models/{model id}</c>. The model id keeps its
    /// slash ("owner/name"), because the server reads the rest of the path as the id.
    /// </summary>
    public static string ModelDownloadUrl(string baseUrl, string model) =>
        $"{baseUrl.TrimEnd('/')}/models/{string.Join('/', model.Split('/').Select(Uri.EscapeDataString))}";

    private async Task<bool> DownloadModelAsync(CancellationToken cancellationToken)
    {
        _logger.LogInformation("Speech to text model {Model} is not on the speech server yet, downloading it", _model);
        using var request = new HttpRequestMessage(HttpMethod.Post, ModelDownloadUrl(_baseUrl, _model));
        if (HasKey)
            request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", _apiKey);
        using var response = await _http.SendAsync(request, cancellationToken);
        if (response.IsSuccessStatusCode)
        {
            _logger.LogInformation("Speech to text model {Model} is ready on the speech server", _model);
            return true;
        }

        _logger.LogWarning("Speech to text model {Model} download failed with status {Status}: {Reason}",
            _model, (int)response.StatusCode, await ReadErrorAsync(response, cancellationToken));
        return false;
    }

    private async Task<HttpResponseMessage> SendTranscriptionAsync(SpeechAudio audio, CancellationToken cancellationToken)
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
        if (HasKey)
            request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", _apiKey);

        return await _http.SendAsync(request, cancellationToken);
    }

    private static async Task<Result<string>> ReadTextAsync(HttpResponseMessage response, CancellationToken cancellationToken)
    {
        await using var body = await response.Content.ReadAsStreamAsync(cancellationToken);
        using var json = await JsonDocument.ParseAsync(body, cancellationToken: cancellationToken);
        var text = json.RootElement.TryGetProperty("text", out var value) ? value.GetString() : null;
        return string.IsNullOrWhiteSpace(text)
            ? Result.Failure<string>(SpeechErrors.Failed)
            : Result.Success(text.Trim());
    }

    private Result<string> LogRefusal(HttpStatusCode status, string reason)
    {
        _logger.LogWarning("Speech to text failed with status {Status} using model {Model}: {Reason}", (int)status, _model, reason);
        return Result.Failure<string>(SpeechErrors.Failed);
    }

    /// <summary>The start of the speech server's error body, so the logs say why it refused.</summary>
    private static async Task<string> ReadErrorAsync(HttpResponseMessage response, CancellationToken cancellationToken)
    {
        var body = await response.Content.ReadAsStringAsync(cancellationToken);
        return body.Length <= 300 ? body : body[..300];
    }
}
