using FluentAssertions;
using FluentValidation;
using GymApp.Common.Application.Messaging;

namespace GymApp.Tests.Architecture.Forms;

/// <summary>
/// What the server takes and refuses in every request that changes something, next to what was agreed
/// (the files in Approved): what must be filled in, how long a text, how large a number.
/// </summary>
public class FormLimitsTests : BaseTest
{
    private const string HowToApprove =
        "a limit of a request in {0} changed. A text longer than its column, or a limit an app does not know, is an error a person " +
        "cannot understand. If the change is meant, run this test with APPROVE_FORMS=1 and commit the file";

    private static readonly string Folder = Path.Combine(RepoRoot, "tests", "GymApp.Tests.Architecture", "Forms", "Approved");

    // Nutrition, success stories and photos are being rebuilt; their own tests hold their limits for now.
    private static readonly string[] BeingRebuilt = ["Nutrition"];

    public static IEnumerable<object[]> Modules() => ModuleNames.Except(BeingRebuilt).Select(module => new object[] { module });

    [Theory]
    [MemberData(nameof(Modules))]
    public void Every_request_is_held_to_the_agreed_limits(string module)
    {
        var file = Path.Combine(Folder, $"{module}.txt");
        var limits = string.Join("\n", Commands(module).SelectMany(Describe)) + "\n";
        if (Environment.GetEnvironmentVariable("APPROVE_FORMS") == "1")
            File.WriteAllText(file, limits);

        limits.Should().NotContain(FormProbe.NotGood).And.NotContain(FormProbe.Breaks).And.Be(File.Exists(file) ? File.ReadAllText(file).ReplaceLineEndings("\n") : "", HowToApprove, module);
    }

    private static IEnumerable<Type> Commands(string module) =>
        GetAssembly(module, "Application").GetTypes()
            .Where(type => type is { IsAbstract: false, ContainsGenericParameters: false } && typeof(IBaseCommand).IsAssignableFrom(type))
            .Where(type => !type.Name.Contains("SuccessStory") && !type.Name.Contains("ProgressPhoto"))
            .OrderBy(type => type.Name, StringComparer.Ordinal);

    private static IEnumerable<string> Describe(Type command) => ProbeOf(command).Describe().Prepend(command.Name);

    internal static FormProbe ProbeOf(Type command) =>
        new(command, command.Assembly.GetTypes()
            .Where(type => !type.IsAbstract && type.IsAssignableTo(typeof(IValidator<>).MakeGenericType(command)))
            .Select(type => (IValidator)Activator.CreateInstance(type, nonPublic: true)!).ToList());
}
