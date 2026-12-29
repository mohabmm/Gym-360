using GymApp.Modules.Training.Domain.Entities;

namespace GymApp.Modules.Training.Application.Exercises;

/// <summary>
/// Finds an exercise the way it is said in the gym: any order of words, either language, «بنش» for the
/// bench press and «ضهر» for every back exercise. Every word has to fit, so more words find less.
/// </summary>
internal sealed class ExerciseSearch
{
    private readonly IReadOnlyList<Word> _words;

    public ExerciseSearch(string? text)
    {
        _words = PlainWords.Of(text).Select(Word.Of).ToList();
    }

    /// <summary>
    /// What is called just that comes first, then the plainest name: «سحب عالي» is the lat pulldown
    /// before its three grips.
    /// </summary>
    public IReadOnlyList<Exercise> In(IReadOnlyList<Exercise> exercises) => _words.Count == 0
        ? exercises
        : exercises
            .Select(exercise => (exercise, said: AsSaid(exercise)))
            .Where(e => _words.All(word => word.Fits(e.said)))
            .OrderByDescending(e => _words.Count(word => word.IsWrittenIn(e.said)))
            .ThenBy(e => PlainWords.Of(e.exercise.Name).Count)
            .ThenBy(e => e.exercise.Name, StringComparer.Ordinal)
            .Select(e => e.exercise)
            .ToList();

    private static string AsSaid(Exercise exercise) => " " + string.Join(' ', PlainWords.Of(exercise.Name)
        .Concat(PlainWords.Of(exercise.NameAr))
        .Concat(exercise.MuscleGroups.Select(muscle => $"#{muscle.ToString().ToLowerInvariant()}")));

    /// <summary>One word of the search: as it is written, or what it means where a word of the name starts.</summary>
    private sealed record Word(string Written, IReadOnlyList<string> Meanings)
    {
        /// <summary>A shorter one counts at the start of a word only: two letters are inside too many.</summary>
        private const int ShortestInside = 3;

        public static Word Of(string word) => new(
            word.Length < ShortestInside ? $" {word}" : word,
            GymWords.For(word).Select(meaning => $" {meaning}").Distinct().ToList());

        public bool IsWrittenIn(string said) => said.Contains(Written, StringComparison.Ordinal);

        public bool Fits(string said) =>
            IsWrittenIn(said) || Meanings.Any(meaning => said.Contains(meaning, StringComparison.Ordinal));
    }
}
