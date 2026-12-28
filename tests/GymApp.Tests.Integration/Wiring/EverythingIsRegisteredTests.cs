using System.Reflection;
using FluentValidation;
using GymApp.Common.Application.Abstractions;
using GymApp.Common.Application.Behaviors;
using GymApp.Common.Application.Messaging;
using GymApp.Tests.Integration.Abstractions;
using MediatR;
using Microsoft.AspNetCore.Routing;
using Microsoft.Extensions.DependencyInjection;
using Quartz;
using Quartz.Impl.Matchers;

namespace GymApp.Tests.Integration.Wiring;

/// <summary>
/// The code of a feature can be perfect and the feature still dead: something it needs was never
/// registered, and nobody knows before a coach presses the button. Here everything the server is made
/// of is created from its real container.
/// </summary>
public sealed class EverythingIsRegisteredTests : BaseIntegrationTest
{
    public EverythingIsRegisteredTests(IntegrationTestWebAppFactory factory) : base(factory) { }

    private static readonly List<Type> ServerTypes = AppDomain.CurrentDomain.GetAssemblies()
        .Where(assembly => assembly.GetName().Name is { } name && name.StartsWith("GymApp.") && !name.StartsWith("GymApp.Tests"))
        .SelectMany(assembly => assembly.GetTypes())
        .Where(type => type is { IsClass: true, IsAbstract: false, IsGenericTypeDefinition: false })
        .ToList();

    /// <summary>Every class of the server that does a job of this kind, with the exact job (IRequestHandler of what).</summary>
    private static List<(Type Class, Type Job)> DoersOf(Type kind) =>
        (from type in ServerTypes
         from job in type.GetInterfaces()
         where job == kind || (job.IsGenericType && job.GetGenericTypeDefinition() == kind)
         select (type, job)).ToList();

    [Theory]
    [InlineData(typeof(IRequestHandler<,>), 200)]
    [InlineData(typeof(INotificationHandler<>), 40)]
    [InlineData(typeof(IValidator<>), 80)]
    [InlineData(typeof(IUserDataProvider), 9)]
    [InlineData(typeof(IUserDataEraser), 8)]
    public void Each_one_can_be_created_and_is_used(Type kind, int atLeast)
    {
        var doers = DoersOf(kind);

        doers.Should().HaveCountGreaterThanOrEqualTo(atLeast);
        doers.Where(doer => Scope.ServiceProvider.GetServices(doer.Job).All(service => service!.GetType() != doer.Class))
            .Select(doer => doer.Class.FullName)
            .Should().BeEmpty("a class nobody registered never runs");
    }

    /// <summary>Only what changes something is checked; rules written for a question would never run.</summary>
    [Fact]
    public void Every_request_has_a_handler_and_its_rules_are_checked_before_it()
    {
        var requests = DoersOf(typeof(IRequest<>));

        requests.Where(request => HandlersOf(request).Count() != 1).Select(request => request.Class.FullName)
            .Should().BeEmpty("a request nobody answers is a dead button");
        requests.Where(request => ChecksRules(request) != typeof(IBaseCommand).IsAssignableFrom(request.Class)).Select(request => request.Class.FullName)
            .Should().BeEmpty("without the check, wrong input goes straight to the gym's data");
        requests.Where(request => !typeof(IBaseCommand).IsAssignableFrom(request.Class))
            .Where(question => Scope.ServiceProvider.GetServices(typeof(IValidator<>).MakeGenericType(question.Class)).Any())
            .Select(question => question.Class.FullName).Should().BeEmpty("these rules look like protection and never run");
    }

    private IEnumerable<object?> HandlersOf((Type Class, Type Job) request) =>
        Scope.ServiceProvider.GetServices(typeof(IRequestHandler<,>).MakeGenericType(request.Class, AnswerOf(request)));

    private bool ChecksRules((Type Class, Type Job) request) =>
        Scope.ServiceProvider.GetServices(typeof(IPipelineBehavior<,>).MakeGenericType(request.Class, AnswerOf(request)))
            .Count(step => step!.GetType().GetGenericTypeDefinition() == typeof(ValidationBehavior<,>)) == 1;

    private static Type AnswerOf((Type Class, Type Job) request) => request.Job.GetGenericArguments()[0];

    [Fact]
    public async Task Every_background_job_has_a_time_to_run_and_can_start()
    {
        var scheduler = await GetService<ISchedulerFactory>().GetScheduler();
        var scheduled = new HashSet<Type>();
        foreach (var key in await scheduler.GetJobKeys(GroupMatcher<JobKey>.AnyGroup()))
        {
            if ((await scheduler.GetTriggersOfJob(key)).Count > 0)
                scheduled.Add((await scheduler.GetJobDetail(key))!.JobType);
        }

        // The import runs when a gym uploads a file, and the daily copy only where a backup folder is set.
        string[] untimed = ["ProcessDataImportJob", "DailyBackupJob"];
        var timed = ServerTypes.Where(type => typeof(IJob).IsAssignableFrom(type) && !untimed.Contains(type.Name)).ToList();
        timed.Should().NotBeEmpty().And.BeSubsetOf(scheduled);
        foreach (var job in timed)
            FluentActions.Invoking(() => ActivatorUtilities.CreateInstance(Scope.ServiceProvider, job)).Should().NotThrow(job.Name);
    }

    [Fact]
    public void Everything_an_address_asks_for_is_there()
    {
        var known = GetService<IServiceProviderIsService>();
        var missing =
            from endpoint in GetService<EndpointDataSource>().Endpoints
            let handler = endpoint.Metadata.GetMetadata<MethodInfo>()
            where handler is not null
            from parameter in handler.GetParameters()
            where parameter.ParameterType.IsInterface && parameter.ParameterType.Namespace!.StartsWith("GymApp") && !known.IsService(parameter.ParameterType)
            select $"{endpoint.DisplayName} needs {parameter.ParameterType.Name}";

        missing.Should().BeEmpty();
    }
}
