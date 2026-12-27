using FluentAssertions;
using GymApp.Common.Domain;
using MediatR;
using Mono.Cecil;
using Mono.Cecil.Cil;

namespace GymApp.Tests.Architecture;

/// <summary>
/// Modules tell each other what happened with integration events. When nobody sends one, whatever
/// waits for it never happens and nothing fails: members' streaks stayed at 0 this way, twice.
/// </summary>
public sealed class EventsReachSomeoneTests : BaseTest
{
    // Waited for on purpose: these belong to features that are not built yet.
    private static readonly string[] NotBuiltYet =
    {
        "CoachOfTheMonthSelectedIntegrationEvent", // nothing chooses a coach of the month
        "MembershipExpiringIntegrationEvent",      // gym memberships with an end date
        "SessionBookedIntegrationEvent",           // booking is not in the first version
    };

    private static IEnumerable<string> Events => ModuleNames
        .SelectMany(module => GetAssembly(module, "IntegrationEvents").GetTypes())
        .Where(type => typeof(IIntegrationEvent).IsAssignableFrom(type) && !type.IsAbstract)
        .Select(type => type.Name);

    private static IEnumerable<string> Heard => ModuleNames
        .SelectMany(module => new[] { GetAssembly(module, "Application"), GetAssembly(module, "Infrastructure") })
        .Append(typeof(Program).Assembly)
        .SelectMany(assembly => assembly.GetTypes())
        .SelectMany(type => type.GetInterfaces())
        .Where(contract => contract.IsGenericType && contract.GetGenericTypeDefinition() == typeof(INotificationHandler<>))
        .Select(contract => contract.GetGenericArguments()[0].Name);

    /// <summary>Every type some product code makes one of.</summary>
    private static HashSet<string> Made() => ModuleNames
        .SelectMany(module => new[] { "Application", "Infrastructure" }.Select(layer => GetAssembly(module, layer).Location))
        .SelectMany(path => ModuleDefinition.ReadModule(path).GetTypes())
        .SelectMany(type => type.Methods)
        .Where(method => method.HasBody)
        .SelectMany(method => method.Body.Instructions)
        .Where(step => step.OpCode == OpCodes.Newobj)
        .Select(step => ((MethodReference)step.Operand).DeclaringType.Name)
        .ToHashSet();

    [Fact]
    public void Everything_a_module_waits_for_is_sent_by_someone() =>
        Events.Intersect(Heard).Except(Made()).Should().BeEquivalentTo(NotBuiltYet);

    [Fact]
    public void Everything_that_is_sent_is_heard_by_someone() =>
        Events.Except(Heard).Should().BeEmpty();
}
