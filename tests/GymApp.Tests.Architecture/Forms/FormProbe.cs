using System.Text.Json;
using System.Text.Json.Nodes;
using FluentValidation;

namespace GymApp.Tests.Architecture.Forms;

/// <summary>
/// Finds out what one command takes the way a person would: a good request is sent again and again with one
/// answer changed (left out, longer, larger, long ago), and each time the rules say yes or no.
/// </summary>
internal sealed class FormProbe
{
    private const int LongestText = 10_000;
    private const int LargestNumber = 10_000_000;

    private readonly Type _command;
    private readonly GoodForm _good;
    private readonly IReadOnlyDictionary<Type, Func<AnswerPlace, string?>> _limitsOf;
    private readonly List<string> _lines = [];

    public FormProbe(Type command, IReadOnlyList<IValidator> rules)
    {
        (_command, _good) = (command, new GoodForm(command, rules));
        _limitsOf = new Dictionary<Type, Func<AnswerPlace, string?>>
        {
            [typeof(string)] = TextLimits,
            [typeof(Guid)] = place => Takes(place, JsonValue.Create(Guid.Empty)) ? "" : ", a real one",
            [typeof(DateTime)] = place => DateLimits(place, day => JsonValue.Create(day)),
            [typeof(DateOnly)] = place => DateLimits(place, day => JsonValue.Create(DateOnly.FromDateTime(day))),
            [typeof(bool)] = _ => null,
            [typeof(decimal)] = place => NumberLimits(place, 100),
        };
    }

    /// <summary>Only a request that is taken as it is shows what one changed answer does.</summary>
    public const string NotGood = "FormSamples needs a right answer:";

    /// <summary>The rule itself fails on this answer: the sender gets "something went wrong" instead of what to correct.</summary>
    public const string Breaks = "the rules break on:";

    public IReadOnlyList<string> Describe()
    {
        _lines.AddRange(_good.Problems().Select(problem => $"  {NotGood} {problem}"));
        if (_lines.Count == 0)
            DescribeAll(_command, AnswerPlace.WholeForm);
        return _lines;
    }

    /// <summary>Whether the rules take the good request with these answers changed, written as JSON.</summary>
    public bool TakesWith(string changes) => _good.ProblemsWith(JsonNode.Parse(changes)!.AsObject()).Count == 0;

    /// <summary>The longest text the rules take for one answer; "Address.City" and "Sets.0.Notes" are answers too.</summary>
    public int LongestTaken(string answer)
    {
        var place = AnswerPlace.Of(answer);
        return LongestTaken(place, TextAt(place));
    }

    /// <summary>The largest number the rules take for one answer.</summary>
    public int LargestTaken(string answer)
    {
        var place = AnswerPlace.Of(answer);
        return Largest(NumberAt(place), int.MaxValue, number => Takes(place, JsonValue.Create(number)));
    }

    private int LongestTaken(AnswerPlace place, string text) =>
        Largest(text.Length, LongestText, length => Takes(place, text.PadRight(length, text[^1])));

    private string TextAt(AnswerPlace place) => _good.AnswerAt(place)!.GetValue<string>();

    private int NumberAt(AnswerPlace place) => _good.AnswerAt(place)!.GetValue<int>();

    private void DescribeAll(Type type, AnswerPlace place)
    {
        foreach (var question in FormSamples.Questions(type))
            Describe(question.PropertyType, place.Inside(question.Name));
    }

    private void Describe(Type type, AnswerPlace place)
    {
        var plain = Nullable.GetUnderlyingType(type) ?? type;
        if (FormSamples.ItemOf(plain) is { } item)
            DescribeList(item, place);
        else if (IsPart(plain) && _good.AnswerAt(place) is JsonObject { Count: > 0 })
            DescribePart(plain, place);
        else if (Limits(plain, place) is { } limits)
            _lines.Add($"  {place}: {Presence(type, place)}{limits}");
    }

    private static bool IsPart(Type type) =>
        type.IsClass && type != typeof(string) && !typeof(Stream).IsAssignableFrom(type);

    private void DescribePart(Type type, AnswerPlace place)
    {
        _lines.Add($"  {place}: {OptionalOrNeeded(place)}");
        DescribeAll(type, place);
    }

    private string OptionalOrNeeded(AnswerPlace place) => Takes(place, null) ? "optional" : "needed";

    private void DescribeList(Type item, AnswerPlace place)
    {
        if (_good.AnswerAt(place) is not JsonArray { Count: 1 } list)
            return;
        var most = Largest(1, 500, count => Takes(place, new JsonArray(Enumerable.Repeat(list[0], count).Select(one => one?.DeepClone()).ToArray())));
        _lines.Add($"  {place}: {OptionalOrNeeded(place)}" +
                   $"{(Takes(place, new JsonArray()) ? "" : ", at least one")}{(most == 500 ? "" : $", at most {most}")}");
        Describe(item, place.Inside("0"));
    }

    private string Presence(Type type, AnswerPlace place)
    {
        if (Nullable.GetUnderlyingType(type) is not null || type.IsClass)
            return OptionalOrNeeded(place);
        if (IsNumber(type))
            return "a number";
        return Takes(place, JsonSerializer.SerializeToNode(Activator.CreateInstance(type))) ? "optional" : "needed";
    }

    private static bool IsNumber(Type type) => type.IsEnum || type.IsPrimitive || type == typeof(decimal);

    /// <summary>Null when there is nothing worth saying about this kind of answer.</summary>
    private string? Limits(Type type, AnswerPlace place)
    {
        if (type.IsEnum)
            return Takes(place, JsonValue.Create(99)) ? ", any number" : ", a known one";
        if (_limitsOf.TryGetValue(type, out var limits))
            return limits(place);
        return type.IsPrimitive ? NumberLimits(place, 1) : null;
    }

    private string TextLimits(AnswerPlace place)
    {
        var text = TextAt(place);
        var longest = LongestTaken(place, text);
        var shortest = Enumerable.Range(1, text.Length).First(length => Takes(place, text[..length]));
        var form = Takes(place, new string('?', text.Length)) ? "" : ", only in its own form";
        return $"{(Takes(place, "") ? "" : ", not blank")}{(shortest == 1 || form == "" ? "" : $", at least {shortest} letters")}" +
               $"{form}, {(longest == LongestText ? "any length" : $"up to {longest} letters")}";
    }

    private string DateLimits(AnswerPlace place, Func<DateTime, JsonNode?> written)
    {
        bool TakesDay(int days) => Takes(place, written(DateTime.UtcNow.AddDays(days)));
        return (TakesDay(-3), TakesDay(3)) switch
        {
            (true, true) => ", any day",
            (true, false) => ", not a coming day",
            (false, true) => ", not a past day",
            _ => ", only today"
        };
    }

    private string NumberLimits(AnswerPlace place, int steps)
    {
        bool TakesStep(int step) => Takes(place, steps == 1 ? JsonValue.Create(step) : JsonValue.Create((decimal)step / steps));
        var good = NumberAt(place) * steps;
        var most = Largest(good, LargestNumber, TakesStep);
        var least = -Largest(-good, LargestNumber, step => TakesStep(-step));
        var few = steps == 1 ? Enumerable.Range(-1, 200).Where(TakesStep).ToList() : [];
        if (few.Count > 1 && few.Count < few[^1] - few[0] + 1)
            return $", one of {string.Join(' ', few)}";
        return $"{(least == -LargestNumber ? "" : $", from {(decimal)least / steps:0.##}")}{(most == LargestNumber ? "" : $", up to {(decimal)most / steps:0.##}")}";
    }

    /// <summary>The largest value still taken, when everything up to it is.</summary>
    private static int Largest(int good, int limit, Func<int, bool> takes)
    {
        if (takes(limit))
            return limit;
        var (yes, no) = (good, limit);
        while (no - yes > 1)
        {
            var middle = yes + (no - yes) / 2;
            (yes, no) = takes(middle) ? (middle, no) : (yes, middle);
        }
        return yes;
    }

    private bool Takes(AnswerPlace place, JsonNode? answer)
    {
        try
        {
            return _good.ProblemsWith(place, answer).Count == 0;
        }
        catch (NullReferenceException) when (answer is null)
        {
            // A whole part is put together by the server itself and is never missing.
            if (_good.AnswerAt(place) is not JsonObject || place.IsInsideAPart)
                _lines.Add($"  {Breaks} {place}");
            return false;
        }
    }
}
