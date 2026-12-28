using System.Reflection;
using System.Runtime.CompilerServices;
using FluentAssertions;

namespace GymApp.Tests.Architecture;

/// <summary>
/// A first password is said once, to whoever gives it. A record prints all it holds, so one that
/// carries a password would put it in a log line or an error report that only names the record.
/// </summary>
public sealed class PasswordsStayUnprintedTests : BaseTest
{
    private const string Secret = "bcdf2345";

    private static IEnumerable<PropertyInfo> FirstPasswords => ModuleNames
        .SelectMany(module => new[] { GetAssembly(module, "Application"), GetAssembly(module, "Presentation") })
        .Append(typeof(Program).Assembly)
        .SelectMany(assembly => assembly.GetTypes())
        .Select(type => type.GetProperty("InitialPassword"))
        .OfType<PropertyInfo>();

    private static string Printed(PropertyInfo password)
    {
        var answer = RuntimeHelpers.GetUninitializedObject(password.DeclaringType!);
        password.SetValue(answer, Secret);
        return answer.ToString()!;
    }

    [Fact]
    public void No_answer_that_carries_a_first_password_prints_it()
    {
        var carriers = FirstPasswords.ToList();

        carriers.Should().HaveCountGreaterThan(5, "the answers of adding people and of a new password carry one");
        carriers.Where(p => Printed(p).Contains(Secret)).Select(p => p.DeclaringType!.FullName).Should().BeEmpty();
    }
}
