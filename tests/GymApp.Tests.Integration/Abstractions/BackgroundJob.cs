using System.Reflection;
using Microsoft.Extensions.DependencyInjection;
using Quartz;

namespace GymApp.Tests.Integration.Abstractions;

/// <summary>Runs one scheduled job now, the way the scheduler would, and waits for it to finish.</summary>
internal static class BackgroundJob
{
    public static async Task RunAsync(IServiceProvider services, string jobName)
    {
        var scheduler = await services.GetRequiredService<ISchedulerFactory>().GetScheduler();
        var detail = await scheduler.GetJobDetail(new JobKey(jobName));
        detail.Should().NotBeNull($"{jobName} must be scheduled");

        using var scope = services.CreateScope();
        var job = (IJob)ActivatorUtilities.CreateInstance(scope.ServiceProvider, detail!.JobType);
        await job.Execute(DispatchProxy.Create<IJobExecutionContext, EmptyContext>());
    }

    /// <summary>Answers every question with the default value (no cancellation, no job data).</summary>
    public class EmptyContext : DispatchProxy
    {
        protected override object? Invoke(MethodInfo? method, object?[]? args) =>
            method!.ReturnType is { IsValueType: true } type && type != typeof(void) ? Activator.CreateInstance(type) : null;
    }
}
