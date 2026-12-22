using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Infrastructure.Tenancy.Provisioning;
using GymApp.Common.Infrastructure.Tenancy.Registry;
using GymApp.Tests.Integration.Abstractions;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.Pt;

/// <summary>
/// pt.voice_session_log (pilot) over HTTP on a real SQL Server and media volume: the coach records a
/// voice report on a session, the member hears it and reads its text, nobody else can, and the whole
/// thing is closed while the gym's flag is off. No speech-to-text key in tests: the text starts as
/// NotConfigured and the coach types it.
/// </summary>
public sealed class VoiceSessionLogIntegrationTests : BaseIntegrationTest
{
    // Minimal MP4/M4A header: size, "ftyp", brand "M4A ".
    private static readonly byte[] M4a =
    {
        0x00, 0x00, 0x00, 0x18, 0x66, 0x74, 0x79, 0x70, 0x4D, 0x34, 0x41, 0x20,
        0x00, 0x00, 0x00, 0x00, 0x4D, 0x34, 0x41, 0x20, 0x6D, 0x70, 0x34, 0x32,
    };

    private Guid _gymId;
    private readonly Guid _coachId = Guid.NewGuid();
    private readonly Guid _traineeId = Guid.NewGuid();
    private readonly Guid _deskId = Guid.NewGuid();

    public VoiceSessionLogIntegrationTests(IntegrationTestWebAppFactory factory)
        : base(factory) { }

    [Fact]
    public async Task Coach_records_a_report_and_only_the_member_hears_and_reads_it()
    {
        var (coach, trainee) = await StartWithSessionAsync();
        var session = await QuickLogAsync(coach);

        // Flag off (opt-in pilot): closed.
        (await UploadAsync(coach, session, M4a)).StatusCode.Should().Be(HttpStatusCode.Forbidden);
        (await trainee.GetAsync($"api/v1/scheduling/sessions/{session}/voice-note")).StatusCode.Should().Be(HttpStatusCode.Forbidden);
        await EnableAsync(FeatureKeys.PtVoiceSessionLog);

        // Nothing recorded yet.
        (await trainee.GetAsync($"api/v1/scheduling/sessions/{session}/voice-note")).StatusCode.Should().Be(HttpStatusCode.NotFound);

        // The member can't record; a non-audio file is refused.
        (await UploadAsync(trainee, session, M4a)).StatusCode.Should().Be(HttpStatusCode.Forbidden);
        var notAudio = await UploadAsync(coach, session, "hello"u8.ToArray());
        (await notAudio.Content.ReadAsStringAsync()).Should().Contain("Audio.UnsupportedType");

        // The coach records: audio saved, text waits for a key.
        var created = await UploadAsync(coach, session, M4a, durationSeconds: 42);
        created.StatusCode.Should().Be(HttpStatusCode.Created, await created.Content.ReadAsStringAsync());
        var note = await DataOf(created);
        note.GetProperty("durationSeconds").GetInt32().Should().Be(42);
        note.GetProperty("transcriptStatus").GetString().Should().Be("NotConfigured");
        note.GetProperty("contentType").GetString().Should().Be("audio/mp4");

        // The member hears it.
        var audio = await trainee.GetAsync($"api/v1/scheduling/sessions/{session}/voice-note/audio");
        audio.StatusCode.Should().Be(HttpStatusCode.OK);
        audio.Content.Headers.ContentType!.MediaType.Should().Be("audio/mp4");
        (await audio.Content.ReadAsByteArrayAsync()).Should().Equal(M4a);

        // The coach types the text; the member reads it.
        (await trainee.PutAsJsonAsync($"api/v1/scheduling/sessions/{session}/voice-note/transcript", new { transcript = "x" }))
            .StatusCode.Should().Be(HttpStatusCode.Forbidden);
        var edited = await coach.PutAsJsonAsync($"api/v1/scheduling/sessions/{session}/voice-note/transcript",
            new { transcript = "  النهارده سكوات ٣ مجموعات على ٦٠ كيلو، المرة الجاية ٦٥  " });
        edited.StatusCode.Should().Be(HttpStatusCode.OK, await edited.Content.ReadAsStringAsync());
        var read = await DataOf(await trainee.GetAsync($"api/v1/scheduling/sessions/{session}/voice-note"));
        read.GetProperty("transcript").GetString().Should().Be("النهارده سكوات ٣ مجموعات على ٦٠ كيلو، المرة الجاية ٦٥");
        read.GetProperty("transcriptStatus").GetString().Should().Be("Done");
        read.GetProperty("transcriptEdited").GetBoolean().Should().BeTrue();

        // Another member and another coach can't hear it.
        var stranger = CreateTraineeClient(Guid.NewGuid(), _gymId);
        stranger.DefaultRequestHeaders.Add("X-Gym-Id", _gymId.ToString());
        (await stranger.GetAsync($"api/v1/scheduling/sessions/{session}/voice-note/audio")).StatusCode.Should().Be(HttpStatusCode.Forbidden);
        var otherCoach = CreateTrainerClient(Guid.NewGuid(), _gymId);
        otherCoach.DefaultRequestHeaders.Add("X-Gym-Id", _gymId.ToString());
        (await otherCoach.GetAsync($"api/v1/scheduling/sessions/{session}/voice-note")).StatusCode.Should().Be(HttpStatusCode.Forbidden);

        // Recording again replaces the audio and clears the old text.
        var again = await UploadAsync(coach, session, M4a, durationSeconds: 10);
        again.StatusCode.Should().Be(HttpStatusCode.Created);
        var replaced = await DataOf(again);
        replaced.GetProperty("id").GetGuid().Should().Be(note.GetProperty("id").GetGuid());
        replaced.GetProperty("durationSeconds").GetInt32().Should().Be(10);
        replaced.GetProperty("transcript").ValueKind.Should().Be(JsonValueKind.Null);
    }

    [Fact]
    public async Task Exercises_read_from_a_report_reach_the_member_only_after_the_coach_confirms_and_the_member_cannot_log_them()
    {
        var (coach, trainee) = await StartWithSessionAsync();
        await EnableAsync(FeatureKeys.PtVoiceSessionLog);
        var session = await QuickLogAsync(coach);
        var logs = $"api/v1/scheduling/sessions/{session}/exercise-logs";

        (await UploadAsync(coach, session, M4a)).StatusCode.Should().Be(HttpStatusCode.Created);
        (await coach.PutAsJsonAsync($"api/v1/scheduling/sessions/{session}/voice-note/transcript",
            new { transcript = "بنش بريس 3 في 10" })).StatusCode.Should().Be(HttpStatusCode.OK);

        // The report alone puts nothing in the session's exercises.
        (await DataOf(await trainee.GetAsync(logs))).GetArrayLength().Should().Be(0);

        // What the review screen sends when the coach confirms.
        var confirmed = new
        {
            items = new[]
            {
                new
                {
                    exerciseName = "Barbell Bench Press", exerciseNameAr = "ضغط الصدر بالبار", orderIndex = 0,
                    measure = "reps", sets = 3, reps = "10",
                    setEntries = new[] { new { reps = 10 }, new { reps = 10 }, new { reps = 10 } },
                },
            },
        };
        (await trainee.PostAsJsonAsync(logs, confirmed)).StatusCode.Should().Be(HttpStatusCode.Forbidden);
        var saved = await coach.PostAsJsonAsync(logs, confirmed);
        saved.StatusCode.Should().Be(HttpStatusCode.Created, await saved.Content.ReadAsStringAsync());

        var seen = await DataOf(await trainee.GetAsync(logs));
        seen.GetArrayLength().Should().Be(1);
        seen[0].GetProperty("exerciseNameAr").GetString().Should().Be("ضغط الصدر بالبار");
        seen[0].GetProperty("setEntries").GetArrayLength().Should().Be(3);
    }

    [Fact]
    public async Task Schema_patch_creates_voice_notes_table_in_old_gym_schemas_idempotently()
    {
        using var scope = Factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<TenantRegistryDbContext>().Database;
        var schema = $"g{Random.Shared.Next(900000, 999999)}_scheduling";

        await db.ExecuteSqlRawAsync($@"
EXEC('CREATE SCHEMA [{schema}]');
CREATE TABLE [{schema}].[sessions] (Id uniqueidentifier NOT NULL PRIMARY KEY);
CREATE TABLE [{schema}].[session_exercise_logs] (Id uniqueidentifier NOT NULL PRIMARY KEY);");
        await db.ExecuteSqlRawAsync(SessionVoiceNotesSchemaPatch.Sql);
        await db.ExecuteSqlRawAsync(SessionVoiceNotesSchemaPatch.Sql); // second deploy: no-op

        (await db.SqlQueryRaw<int>(
            "SELECT COUNT(*) AS Value FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = {0} AND TABLE_NAME = 'session_voice_notes'",
            schema).SingleAsync()).Should().Be(1);
    }

    private async Task<(HttpClient Coach, HttpClient Trainee)> StartWithSessionAsync()
    {
        _gymId = await PtTestGym.RegisterAsync(Factory.Services, _traineeId);
        var desk = CreateStaffClient(_deskId, _gymId);
        var coach = CreateTrainerClient(_coachId, _gymId);
        var trainee = CreateTraineeClient(_traineeId, _gymId);
        foreach (var c in new[] { desk, coach, trainee })
            c.DefaultRequestHeaders.Add("X-Gym-Id", _gymId.ToString());

        (await desk.PostAsJsonAsync("api/v1/billing/packages/quick-assign", new
        {
            gymId = _gymId, trainerId = _coachId, memberId = _traineeId,
            sessionCount = 2, assignedBy = _deskId, isTrial = true,
        })).StatusCode.Should().Be(HttpStatusCode.Created);
        return (coach, trainee);
    }

    private async Task<Guid> QuickLogAsync(HttpClient coach)
    {
        var response = await coach.PostAsJsonAsync("api/v1/scheduling/sessions/quick-log", new { memberId = _traineeId });
        var body = await response.Content.ReadAsStringAsync();
        response.StatusCode.Should().Be(HttpStatusCode.OK, body);
        return JsonDocument.Parse(body).RootElement.GetProperty("data").GetProperty("sessionId").GetGuid();
    }

    private static Task<HttpResponseMessage> UploadAsync(HttpClient client, Guid sessionId, byte[] bytes, int durationSeconds = 5)
    {
        var file = new ByteArrayContent(bytes);
        file.Headers.ContentType = new MediaTypeHeaderValue("audio/mp4");
        var form = new MultipartFormDataContent
        {
            { file, "file", "report.m4a" },
            { new StringContent(durationSeconds.ToString()), "durationSeconds" },
        };
        return client.PostAsync($"api/v1/scheduling/sessions/{sessionId}/voice-note", form);
    }

    private async Task EnableAsync(string key)
    {
        using var scope = Factory.Services.CreateScope();
        var admin = scope.ServiceProvider.GetRequiredService<IFeatureFlagAdminService>();
        (await admin.SetOverrideAsync(_gymId, new FlagOverrideChange(key, true, "test"), new AdminActor(Guid.NewGuid(), "test")))
            .IsSuccess.Should().BeTrue();
    }

    private static async Task<JsonElement> DataOf(HttpResponseMessage response) =>
        JsonDocument.Parse(await response.Content.ReadAsStringAsync()).RootElement.GetProperty("data").Clone();
}
