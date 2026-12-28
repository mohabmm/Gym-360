using System.Collections;
using System.Reflection;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Text.Json.Serialization;
using GymApp.Common.Application.Time;

namespace GymApp.Tests.Architecture.Forms;

/// <summary>A well filled-in request for any command, written as JSON so that one answer can be changed at a time.</summary>
internal static class FormSamples
{
    public static readonly JsonSerializerOptions Json = new()
    {
        PropertyNameCaseInsensitive = true,
        Converters = { new FileConverter() }
    };

    /// <summary>Answers that are only right in a certain form, by the name of the question.</summary>
    private static readonly Dictionary<string, string> Texts = new(StringComparer.OrdinalIgnoreCase)
    {
        ["Email"] = "mona@example.com", ["Phone"] = "+201001234567", ["PhoneNumber"] = "+201001234567",
        ["NewPin"] = "1234", ["CurrentPin"] = "1234", ["Password"] = "StrongP@ss1", ["NewPassword"] = "StrongP@ss1",
        ["OldPassword"] = "StrongP@ss1", ["CurrentPassword"] = "StrongP@ss1", ["TemporaryPassword"] = "StrongP@ss1",
        ["DayOfWeek"] = "Sunday", ["WeightUnit"] = "Kg", ["MeasurementUnit"] = "Cm", ["NationalId"] = "29001011234567",
        ["MuscleGroups"] = "Chest", ["Equipment"] = "Barbell", ["Category"] = "Strength", ["Gender"] = "Female", ["Code"] = "123456",
        ["BillingEmail"] = "gym@example.com", ["PlanTier"] = "Pro", ["DashboardMode"] = "Unified",
    };

    /// <summary>Answers one command wants and no other: "Command.Question".</summary>
    private static readonly Dictionary<string, JsonNode?> OneForm = new()
    {
        ["CreateExerciseCommand.Scope"] = "Global",
        ["CreateConversationCommand.Participant2"] = "22222222-2222-2222-2222-222222222222",
        ["DeployChangesCommand.Scope"] = "gym",
        ["LogBodyMetricCommand.Source"] = "TrainerMeasured",
        ["SetProgressGoalCommand.Goal"] = "LoseFat",
        ["RegisterDeviceTokenCommand.Platform"] = "Android",
        ["SendMessageCommand.MediaType"] = "Image",
        ["CreateAdminUserCommand.AdminRole"] = "support",
        ["SetAdminUserStatusCommand.Status"] = "active",
        ["RegisterUserCommand.Role"] = "Trainee",
        ["RecordConsentCommand.ConsentType"] = "Marketing",
    };

    /// <summary>Measures where 4 is not a right number for anybody.</summary>
    private static readonly Dictionary<string, int> Numbers = new()
    {
        ["DurationMinutes"] = 60, ["SessionDurationMinutes"] = 60, ["Weight"] = 80, ["WeightKg"] = 80, ["HeightCm"] = 170,
        ["Chest"] = 90, ["Waist"] = 90, ["Hips"] = 90, ["Neck"] = 40, ["LeftArm"] = 30, ["RightArm"] = 30,
        ["LeftThigh"] = 50, ["RightThigh"] = 50, ["LeftCalf"] = 35, ["RightCalf"] = 35,
    };

    public static JsonObject Of(Type command) => Fill(command, command.Name, new HashSet<Type>());

    private static JsonObject Fill(Type type, string path, HashSet<Type> above)
    {
        var form = new JsonObject();
        foreach (var question in Questions(type))
            form[question.Name] = Answer(question.PropertyType, question.Name, $"{path}.{question.Name}", [.. above, type]);
        return form;
    }

    /// <summary>What the sender fills in: everything that can be set, not what the command works out itself.</summary>
    public static IEnumerable<PropertyInfo> Questions(Type type)
    {
        var given = type.GetConstructors().SelectMany(constructor => constructor.GetParameters())
            .Select(parameter => parameter.Name!).ToHashSet(StringComparer.OrdinalIgnoreCase);
        return type.GetProperties(BindingFlags.Public | BindingFlags.Instance)
            .Where(question => question.GetIndexParameters().Length == 0 && (question.CanWrite || given.Contains(question.Name)));
    }

    private static JsonNode? Answer(Type type, string name, string path, HashSet<Type> above)
    {
        if (OneForm.TryGetValue(path, out var special))
            return special?.DeepClone();

        type = Nullable.GetUnderlyingType(type) ?? type;
        if (Simple(type, name) is { } simple)
            return simple;
        if (ItemOf(type) is { } item)
            return above.Contains(item) ? new JsonArray() : new JsonArray(Answer(item, name, path, above));
        return IsMap(type) || above.Contains(type) ? new JsonObject() : Fill(type, path, above);
    }

    /// <summary>One right answer for each kind of question, by the name of the question where that matters.</summary>
    private static readonly Dictionary<Type, Func<string, JsonNode?>> SimpleAnswers = new()
    {
        [typeof(string)] = name => Texts.GetValueOrDefault(name, "text"),
        [typeof(Guid)] = _ => JsonValue.Create(new Guid("11111111-1111-1111-1111-111111111111")),
        [typeof(bool)] = _ => JsonValue.Create(false),
        [typeof(DateTime)] = _ => JsonValue.Create(DateTime.UtcNow),
        [typeof(DateOnly)] = _ => JsonValue.Create(GymCalendar.LocalDate(DateTime.UtcNow)),
        [typeof(TimeOnly)] = TimeOfDay,
        [typeof(TimeSpan)] = TimeOfDay,
        [typeof(byte[])] = _ => JsonValue.Create("AAAA"),
        [typeof(decimal)] = Number,
    };

    // Today from its first minute, in Cairo: right at any hour the tests run, also for a session that must have begun.
    private static JsonNode? TimeOfDay(string name) => JsonValue.Create(name.Contains("End") ? "11:00:00" : "00:00:00");

    private static JsonNode? Number(string name) => JsonValue.Create(Numbers.GetValueOrDefault(name, 4));

    private static JsonNode? Simple(Type type, string name)
    {
        if (SimpleAnswers.TryGetValue(type, out var answer))
            return answer(name);
        if (typeof(Stream).IsAssignableFrom(type))
            return JsonValue.Create("AAAA");
        if (type.IsEnum)
            return JsonValue.Create(Convert.ToInt32(Enum.GetValues(type).GetValue(0)));
        return type.IsPrimitive ? Number(name) : null;
    }

    public static Type? ItemOf(Type type) =>
        type == typeof(string) || type == typeof(byte[]) || IsMap(type) || !typeof(IEnumerable).IsAssignableFrom(type) ? null
        : type.IsArray ? type.GetElementType()
        : type.GetGenericArguments().SingleOrDefault();

    private static bool IsMap(Type type) => type.IsGenericType && type.GetGenericArguments().Length == 2;

    private sealed class FileConverter : JsonConverter<Stream>
    {
        public override Stream Read(ref Utf8JsonReader reader, Type type, JsonSerializerOptions options) =>
            new MemoryStream(reader.GetBytesFromBase64());

        public override void Write(Utf8JsonWriter writer, Stream value, JsonSerializerOptions options) => throw new NotSupportedException();
    }
}
