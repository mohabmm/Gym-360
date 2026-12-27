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
    private readonly IReadOnlyList<IValidator> _rules;
    private readonly JsonObject _good;
    private readonly List<string> _lines = [];

    public FormProbe(Type command, IReadOnlyList<IValidator> rules)
    {
        (_command, _rules, _good) = (command, rules, FormSamples.Of(command));
    }

    /// <summary>Only a request that is taken as it is shows what one changed answer does.</summary>
    public const string NotGood = "FormSamples needs a right answer:";

    /// <summary>The rule itself fails on this answer: the sender gets "something went wrong" instead of what to correct.</summary>
    public const string Breaks = "the rules break on:";

    public IReadOnlyList<string> Describe()
    {
        _lines.AddRange(Problems(_good).Select(problem => $"  {NotGood} {problem}"));
        if (_lines.Count == 0)
            DescribeAll(_command, []);
        return _lines;
    }

    /// <summary>Whether the rules take the good request with these answers changed, written as JSON.</summary>
    public bool TakesWith(string changes)
    {
        var form = _good.DeepClone().AsObject();
        foreach (var (question, answer) in JsonNode.Parse(changes)!.AsObject())
            form[question] = answer?.DeepClone();
        return Problems(form).Count == 0;
    }

    /// <summary>The longest text the rules take for one answer; "Address.City" and "Sets.0.Notes" are answers too.</summary>
    public int LongestTaken(string answer)
    {
        var path = answer.Split('.');
        var text = Read(_good, path)!.GetValue<string>();
        return Largest(text.Length, LongestText, length => Takes(path, text.PadRight(length, text[^1])));
    }

    /// <summary>The largest number the rules take for one answer.</summary>
    public int LargestTaken(string answer)
    {
        var path = answer.Split('.');
        return Largest(Read(_good, path)!.GetValue<int>(), int.MaxValue, number => Takes(path, JsonValue.Create(number)));
    }

    private void DescribeAll(Type type, string[] path)
    {
        foreach (var question in FormSamples.Questions(type))
            Describe(question.PropertyType, [.. path, question.Name]);
    }

    private void Describe(Type type, string[] path)
    {
        var plain = Nullable.GetUnderlyingType(type) ?? type;
        if (FormSamples.ItemOf(plain) is { } item)
            DescribeList(item, path);
        else if (plain.IsClass && plain != typeof(string) && !typeof(Stream).IsAssignableFrom(plain) && Read(_good, path) is JsonObject { Count: > 0 })
            DescribePart(plain, path);
        else if (Limits(plain, path) is { } limits)
            _lines.Add($"  {string.Join('.', path)}: {Presence(type, path)}{limits}");
    }

    private void DescribePart(Type type, string[] path)
    {
        _lines.Add($"  {string.Join('.', path)}: {(Takes(path, null) ? "optional" : "needed")}");
        DescribeAll(type, path);
    }

    private void DescribeList(Type item, string[] path)
    {
        if (Read(_good, path) is not JsonArray { Count: 1 } list)
            return;
        var most = Largest(1, 500, count => Takes(path, new JsonArray(Enumerable.Repeat(list[0], count).Select(one => one?.DeepClone()).ToArray())));
        _lines.Add($"  {string.Join('.', path)}: {(Takes(path, null) ? "optional" : "needed")}" +
                   $"{(Takes(path, new JsonArray()) ? "" : ", at least one")}{(most == 500 ? "" : $", at most {most}")}");
        Describe(item, [.. path, "0"]);
    }

    private string Presence(Type type, string[] path)
    {
        var canBeEmpty = Nullable.GetUnderlyingType(type) is not null || type.IsClass;
        if (!canBeEmpty && (type.IsEnum || type.IsPrimitive || type == typeof(decimal)))
            return "a number";
        return Takes(path, canBeEmpty ? null : JsonSerializer.SerializeToNode(Activator.CreateInstance(type))) ? "optional" : "needed";
    }

    /// <summary>Null when there is nothing worth saying about this kind of answer.</summary>
    private string? Limits(Type type, string[] path) => type switch
    {
        _ when type == typeof(string) => TextLimits(path),
        _ when type == typeof(Guid) => Takes(path, JsonValue.Create(Guid.Empty)) ? "" : ", a real one",
        _ when type == typeof(DateTime) || type == typeof(DateOnly) => DateLimits(type, path),
        { IsEnum: true } => Takes(path, JsonValue.Create(99)) ? ", any number" : ", a known one",
        _ when type == typeof(bool) || type == typeof(TimeOnly) || type == typeof(TimeSpan) => null,
        { IsPrimitive: true } => NumberLimits(path, 1),
        _ when type == typeof(decimal) => NumberLimits(path, 100),
        _ => null
    };

    private string TextLimits(string[] path)
    {
        var text = Read(_good, path)!.GetValue<string>();
        var longest = Largest(text.Length, LongestText, length => Takes(path, text.PadRight(length, text[^1])));
        var shortest = Enumerable.Range(1, text.Length).First(length => Takes(path, text[..length]));
        var form = Takes(path, new string('?', text.Length)) ? "" : ", only in its own form";
        return $"{(Takes(path, "") ? "" : ", not blank")}{(shortest == 1 || form == "" ? "" : $", at least {shortest} letters")}" +
               $"{form}, {(longest == LongestText ? "any length" : $"up to {longest} letters")}";
    }

    private string DateLimits(Type type, string[] path)
    {
        bool TakesDay(int days) => Takes(path, type == typeof(DateOnly)
            ? JsonValue.Create(DateOnly.FromDateTime(DateTime.UtcNow.AddDays(days)))
            : JsonValue.Create(DateTime.UtcNow.AddDays(days)));
        return (TakesDay(-3), TakesDay(3)) switch
        {
            (true, true) => ", any day",
            (true, false) => ", not a coming day",
            (false, true) => ", not a past day",
            _ => ", only today"
        };
    }

    private string NumberLimits(string[] path, int steps)
    {
        bool TakesStep(int step) => Takes(path, steps == 1 ? JsonValue.Create(step) : JsonValue.Create((decimal)step / steps));
        var good = (int)(Read(_good, path)!.GetValue<int>() * steps);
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

    private bool Takes(string[] path, JsonNode? answer)
    {
        var form = _good.DeepClone().AsObject();
        var parent = Read(form, path[..^1])!;
        if (parent is JsonArray list)
            list[int.Parse(path[^1])] = answer;
        else
            parent[path[^1]] = answer;
        try
        {
            return Problems(form).Count == 0;
        }
        catch (NullReferenceException) when (answer is null)
        {
            // A whole part is put together by the server itself and is never missing.
            if (Read(_good, path) is not JsonObject || path.Length > 1)
                _lines.Add($"  {Breaks} {string.Join('.', path)}");
            return false;
        }
    }

    private static JsonNode? Read(JsonNode form, string[] path) =>
        path.Aggregate((JsonNode?)form, (node, name) => node is JsonArray list ? list[int.Parse(name)] : node![name]);

    private List<string> Problems(JsonObject form)
    {
        var command = form.Deserialize(_command, FormSamples.Json)!;
        IValidationContext Context() => (IValidationContext)Activator.CreateInstance(typeof(ValidationContext<>).MakeGenericType(_command), command)!;
        return _rules.SelectMany(rule => rule.Validate(Context()).Errors).Select(error => $"{error.PropertyName}: {error.ErrorMessage}").ToList();
    }
}
