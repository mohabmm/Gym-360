using System.Reflection;
using Microsoft.Extensions.DependencyInjection;
using Quartz;
using Quartz.Impl.Matchers;

namespace GymApp.Tests.Integration.Abstractions;

/// <summary>Runs one scheduled job now, the way the scheduler would, and waits for it to finish.</summary>
internal static class BackgroundJob
{
    public static async Task RunAsync(IServiceProvider services, string jobName)
    {
        var scheduler = await services.GetRequiredService<ISchedulerFactory>().GetScheduler();
        var detail = await scheduler.GetJobDetail(new JobKey(jobName));
        detail.Should().NotBeNull($"{jobName} must be scheduled");

        await ExecuteAsync(services, detail!);
    }

    /// <summary>Runs what the product has queued to be done once, such as the uploads waiting to be imported.</summary>
    public static async Task RunQueuedAsync(IServiceProvider services, string group)
    {
        var scheduler = await services.GetRequiredService<ISchedulerFactory>().GetScheduler();
        var queued = await scheduler.GetJobKeys(GroupMatcher<JobKey>.GroupEquals(group));
        queued.Should().NotBeEmpty($"something in {group} must be waiting");
        foreach (var key in queued)
        {
            await ExecuteAsync(services, (await scheduler.GetJobDetail(key))!);
            await scheduler.DeleteJob(key);
        }
    }

    private static async Task ExecuteAsync(IServiceProvider services, IJobDetail detail)
    {
        using var scope = services.CreateScope();
        var context = DispatchProxy.Create<IJobExecutionContext, RunContext>();
        ((RunContext)(object)context).JobData = detail.JobDataMap;
        var job = (IJob)ActivatorUtilities.CreateInstance(scope.ServiceProvider, detail.JobType);
        await job.Execute(context);
    }

    /// <summary>Knows the job's data and answers every other question with the default value (no cancellation).</summary>
    public class RunContext : DispatchProxy
    {
        public JobDataMap JobData { get; set; } = new();

        protected override object? Invoke(MethodInfo? method, object?[]? args) => method!.ReturnType switch
        {
            { } type when type == typeof(JobDataMap) => JobData,
            { IsValueType: true } type when type != typeof(void) => Activator.CreateInstance(type),
            _ => null,
        };
    }
}
