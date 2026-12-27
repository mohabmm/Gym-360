using System.Text.Json.Nodes;
using GymApp.Tests.Architecture.Forms;

namespace GymApp.Tests.Integration.Access;

/// <summary>The right answer to a question of the server, by its name, about one gym and its first member.</summary>
internal sealed class AnswersAbout
{
    /// <summary>Answers that are the same for every gym.</summary>
    private static readonly Dictionary<string, string> Plain = new(StringComparer.OrdinalIgnoreCase)
    {
        ["page"] = "1", ["month"] = "1", ["pageSize"] = "20", ["year"] = "2026",
        ["from"] = "2026-12-01", ["startDate"] = "2026-12-01", ["date"] = "2026-12-01", ["weekStart"] = "2026-12-01",
        ["to"] = "2026-12-31", ["endDate"] = "2026-12-31",
        ["phone"] = "%2B201001234567",
    };

    private readonly Dictionary<string, Guid> _ids;

    public AnswersAbout(BusyGym gym) => _ids = new Dictionary<string, Guid>(StringComparer.OrdinalIgnoreCase)
    {
        ["gymId"] = gym.Id, ["queryGymId"] = gym.Id,
        ["participant2"] = gym.Member, ["memberId"] = gym.Member, ["clientId"] = gym.Member, ["traineeId"] = gym.Member, ["userId"] = gym.Member,
        ["trainerId"] = gym.Coach, ["coachId"] = gym.Coach,
        ["sessionId"] = gym.SessionId,
        ["ownerId"] = gym.Owner,
    };

    public Guid? IdOf(string name) => _ids.TryGetValue(name, out var id) ? id : null;

    public string? InLink(string name) => IdOf(name)?.ToString() ?? Plain.GetValueOrDefault(name);

    /// <summary>The form filled in about the member; empty for an address that takes none of ours.</summary>
    public JsonObject Form(Type? form)
    {
        if (form is not { IsClass: true } || !IsOurs(form))
            return [];
        var answers = FormSamples.Of(form);
        foreach (var question in answers.Select(answer => answer.Key).Where(_ids.ContainsKey).ToList())
            answers[question] = IdOf(question).ToString();
        return answers;
    }

    private static bool IsOurs(Type form) => form.Namespace?.StartsWith("GymApp") == true;

    /// <summary>For a part of an address that is about nobody we know.</summary>
    public static string Other(string part) =>
        part.Contains(":guid") ? "99999999-9999-9999-9999-999999999999" : part.Contains("type") ? "sessions" : part.Contains("scope") ? "all" : "before";
}
