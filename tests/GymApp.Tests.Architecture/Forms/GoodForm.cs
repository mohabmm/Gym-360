using System.Text.Json;
using System.Text.Json.Nodes;
using FluentValidation;

namespace GymApp.Tests.Architecture.Forms;

/// <summary>A right request for one command, and what the rules say about it and about it with other answers.</summary>
internal sealed class GoodForm
{
    private readonly Type _command;
    private readonly IReadOnlyList<IValidator> _rules;
    private readonly JsonObject _form;

    public GoodForm(Type command, IReadOnlyList<IValidator> rules) =>
        (_command, _rules, _form) = (command, rules, FormSamples.Of(command));

    public JsonNode? AnswerAt(AnswerPlace place) => place.In(_form);

    public List<string> Problems() => ProblemsOf(_form);

    public List<string> ProblemsWith(AnswerPlace place, JsonNode? answer)
    {
        var form = _form.DeepClone().AsObject();
        place.Put(answer, form);
        return ProblemsOf(form);
    }

    public List<string> ProblemsWith(JsonObject changes)
    {
        var form = _form.DeepClone().AsObject();
        foreach (var (question, answer) in changes)
            form[question] = answer?.DeepClone();
        return ProblemsOf(form);
    }

    private List<string> ProblemsOf(JsonObject form)
    {
        var command = form.Deserialize(_command, FormSamples.Json)!;
        IValidationContext Context() => (IValidationContext)Activator.CreateInstance(typeof(ValidationContext<>).MakeGenericType(_command), command)!;
        return _rules.SelectMany(rule => rule.Validate(Context()).Errors).Select(error => $"{error.PropertyName}: {error.ErrorMessage}").ToList();
    }
}
