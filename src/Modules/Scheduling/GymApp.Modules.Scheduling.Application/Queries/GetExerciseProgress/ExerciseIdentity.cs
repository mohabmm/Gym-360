using System.Text;
using GymApp.Modules.Scheduling.Domain.Entities;

namespace GymApp.Modules.Scheduling.Application.Queries.GetExerciseProgress;

/// <summary>
/// Which logs are the same exercise. The coach picks it from the library once, writes its Arabic name
/// by hand another time and says it to the phone a third: one exercise, one line of progress. Logs
/// are the same when they share a library id or a name, in either language.
/// </summary>
internal sealed class ExerciseIdentity
{
    private readonly Dictionary<string, string> _keys = new(StringComparer.Ordinal);

    private ExerciseIdentity() { }

    public static ExerciseIdentity Of(IEnumerable<SessionExerciseLog> logs)
    {
        var identity = new ExerciseIdentity();
        // The ones that say most (an id, both names) first: they are what joins the others.
        foreach (var log in logs.OrderByDescending(l => NamesOf(l).Count()))
            identity.Learn(log);
        return identity;
    }

    public string KeyOf(SessionExerciseLog log) =>
        NamesOf(log).Select(name => _keys.GetValueOrDefault(name)).FirstOrDefault(key => key is not null) ?? OwnKey(log);

    private void Learn(SessionExerciseLog log)
    {
        var key = KeyOf(log);
        foreach (var name in NamesOf(log))
            _keys.TryAdd(name, key);
    }

    /// <summary>The library id, else the name ignoring case and spacing.</summary>
    private static string OwnKey(SessionExerciseLog log) =>
        log.ExerciseId?.ToString() ?? string.Join(' ', Words(log.ExerciseName.ToLowerInvariant()));

    private static IEnumerable<string> NamesOf(SessionExerciseLog log)
    {
        if (log.ExerciseId is { } id)
            yield return id.ToString();
        foreach (var name in new[] { log.ExerciseName, log.ExerciseNameAr })
        {
            if (Plain(name) is { Length: > 0 } plain)
                yield return plain;
        }
    }

    /// <summary>«السحب العالى» and «سحب عالي»: one spelling of alef, yaa and taa marbuta, and no «ال».</summary>
    private static string Plain(string? name)
    {
        var plain = new StringBuilder((name ?? string.Empty).ToLowerInvariant())
            .Replace('أ', 'ا').Replace('إ', 'ا').Replace('آ', 'ا').Replace('ى', 'ي').Replace('ة', 'ه').Replace('-', ' ');
        return string.Join(' ', Words(plain.ToString()).Select(WithoutArticle));
    }

    private static string[] Words(string text) => text.Split(' ', StringSplitOptions.RemoveEmptyEntries);

    private static string WithoutArticle(string word) =>
        word.Length > 4 && word.StartsWith("ال", StringComparison.Ordinal) ? word[2..] : word;
}
