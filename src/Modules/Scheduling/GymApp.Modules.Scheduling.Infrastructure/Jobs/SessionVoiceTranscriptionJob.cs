using GymApp.Common.Application.Media;
using GymApp.Common.Application.Tenancy;
using GymApp.Common.Infrastructure.Tenancy;
using GymApp.Modules.Scheduling.Application.VoiceNotes;
using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.Repositories;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;
using Quartz;

namespace GymApp.Modules.Scheduling.Infrastructure.Jobs;

/// <summary>
/// pt.voice_session_log: turns waiting voice reports (status Pending) into text, a few per gym per
/// run, so an upload never waits on the speech model (a self-hosted Whisper on CPU can take
/// minutes). Does nothing while speech to text is not set up.
///
/// Tenancy-aware: in Hard mode each gym's reports are read inside that gym's tenant scope.
/// </summary>
[DisallowConcurrentExecution]
internal sealed class SessionVoiceTranscriptionJob : IJob
{
    private const int PerGymPerRun = 3;

    private readonly IServiceScopeFactory _scopeFactory;
    private readonly TenancyOptions _tenancyOptions;
    private readonly ILogger<SessionVoiceTranscriptionJob> _logger;

    public SessionVoiceTranscriptionJob(
        IServiceScopeFactory scopeFactory,
        IOptions<TenancyOptions> tenancyOptions,
        ILogger<SessionVoiceTranscriptionJob> logger)
    {
        _scopeFactory = scopeFactory;
        _tenancyOptions = tenancyOptions.Value;
        _logger = logger;
    }

    public async Task Execute(IJobExecutionContext context)
    {
        var ct = context.CancellationToken;
        if (_tenancyOptions.Mode != TenancyMode.Hard)
        {
            await ProcessAsync(null, ct);
            return;
        }

        IReadOnlyList<GymRegistration> gyms;
        using (var registryScope = _scopeFactory.CreateScope())
            gyms = await registryScope.ServiceProvider.GetRequiredService<IGymRegistry>().GetActiveAsync(ct);

        foreach (var gym in gyms)
            await ProcessAsync(gym, ct);
    }

    private async Task ProcessAsync(GymRegistration? gym, CancellationToken ct)
    {
        using var scope = _scopeFactory.CreateScope();
        var sp = scope.ServiceProvider;
        if (gym is not null)
            sp.GetRequiredService<ITenantContextAccessor>().Set(gym.GymId, gym.SchemaPrefix, isOwnerScope: false);

        var transcription = sp.GetRequiredService<SessionVoiceTranscription>();
        if (!transcription.IsConfigured)
            return;

        try
        {
            var pending = await sp.GetRequiredService<ISessionVoiceNoteRepository>().GetPendingAsync(PerGymPerRun, ct);
            var audio = sp.GetRequiredService<IAudioStorage>();
            foreach (var note in pending)
                await TranscribeAsync(note, audio, transcription, ct);
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            // A gym whose schema has no voice-report table yet, or a database hiccup: try again next run.
            _logger.LogWarning(ex, "SessionVoiceTranscriptionJob[{Prefix}] skipped this run", gym?.SchemaPrefix ?? "soft");
        }
    }

    private static async Task TranscribeAsync(
        SessionVoiceNote note, IAudioStorage audio, SessionVoiceTranscription transcription, CancellationToken ct)
    {
        await transcription.TranscribeAndSaveAsync(note, await ReadAllAsync(audio, note.StorageKey, ct), ct);
    }

    private static async Task<byte[]?> ReadAllAsync(IAudioStorage audio, string key, CancellationToken ct)
    {
        var file = await audio.OpenAsync(key, ct);
        if (file is null)
            return null;

        await using (file.Content)
        {
            using var memory = new MemoryStream();
            await file.Content.CopyToAsync(memory, ct);
            return memory.ToArray();
        }
    }
}
