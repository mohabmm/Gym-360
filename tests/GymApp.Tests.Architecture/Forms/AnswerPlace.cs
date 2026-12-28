using System.Text.Json.Nodes;

namespace GymApp.Tests.Architecture.Forms;

/// <summary>Where one answer stands in a form; "Address.City" and "Sets.0.Notes" are answers too.</summary>
internal sealed class AnswerPlace
{
    public static readonly AnswerPlace WholeForm = new([]);

    private readonly string[] _path;

    private AnswerPlace(string[] path) => _path = path;

    public static AnswerPlace Of(string answer) => new(answer.Split('.'));

    public AnswerPlace Inside(string question) => new([.. _path, question]);

    public bool IsInsideAPart => _path.Length > 1;

    public JsonNode? In(JsonNode form) =>
        _path.Aggregate((JsonNode?)form, (node, name) => node is JsonArray list ? list[int.Parse(name)] : node![name]);

    public void Put(JsonNode? answer, JsonObject form)
    {
        var parent = new AnswerPlace(_path[..^1]).In(form)!;
        if (parent is JsonArray list)
            list[int.Parse(_path[^1])] = answer;
        else
            parent[_path[^1]] = answer;
    }

    public override string ToString() => string.Join('.', _path);
}
