using FluentValidation;
using GymApp.Common.Application.Abstractions;
using GymApp.Common.Application.Behaviors;
using GymApp.Common.Infrastructure.Interceptors;
using GymApp.Common.Infrastructure.Persistence;
using GymApp.Common.Infrastructure.Tenancy;
using GymApp.Modules.Scheduling.Application.Abstractions;
using GymApp.Modules.Scheduling.Application.Contracts;
using GymApp.Modules.Scheduling.Domain.Repositories;
using GymApp.Modules.Scheduling.Infrastructure.Persistence;
using GymApp.Modules.Scheduling.Infrastructure.Repositories;
using GymApp.Modules.Scheduling.Infrastructure.Services;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Quartz;

namespace GymApp.Modules.Scheduling.Infrastructure;

public static class SchedulingModuleRegistration
{
    public static IServiceCollection AddSchedulingModule(
        this IServiceCollection services,
        IConfiguration configuration)
    {
        services.AddDbContext<SchedulingDbContext>((sp, options) =>
        {
            options.UseSqlServer(configuration.GetConnectionString("Database"), sql => sql.RunAgainAfterDeadlock())
                .UseTenantSchemaResolution()
                .AddInterceptors(sp.GetRequiredService<ConvertDomainEventsToOutboxMessagesInterceptor>());
        });

        services.AddScoped<ISchedulingUnitOfWork>(sp => sp.GetRequiredService<SchedulingDbContext>());

        services.AddScoped<ITrainerAvailabilityRepository, TrainerAvailabilityRepository>();
        services.AddScoped<ISessionRepository, SessionRepository>();
        services.AddScoped<ISessionVoiceNoteRepository, SessionVoiceNoteRepository>();
        services.AddScoped<GymApp.Modules.Scheduling.Application.VoiceNotes.SessionVoiceNoteAccess>();
        services.AddScoped<GymApp.Modules.Scheduling.Application.VoiceNotes.SessionVoiceTranscription>();
        services.AddScoped<GymApp.Modules.Scheduling.Application.Commands.QuickLogSession.QuickLogStateLoader>();

        // pt.voice_session_log: background speech to text for coaches' voice reports.
        var voicePollSeconds = Math.Max(5, configuration.GetValue("Speech:PollSeconds", 15));
        services.AddQuartz(q =>
        {
            var jobKey = new JobKey(nameof(Jobs.SessionVoiceTranscriptionJob));
            q.AddJob<Jobs.SessionVoiceTranscriptionJob>(opts => opts.WithIdentity(jobKey));
            q.AddTrigger(opts => opts
                .ForJob(jobKey)
                .WithIdentity($"{nameof(Jobs.SessionVoiceTranscriptionJob)}-trigger")
                .WithSimpleSchedule(schedule => schedule.WithIntervalInSeconds(voicePollSeconds).RepeatForever()));
        });

        services.AddScoped<IGymSessionPolicyService, GymSessionPolicyService>();
        services.AddScoped<ISessionPackageService, SessionPackageService>();
        services.AddScoped<ISessionPackageLookup, SessionPackageLookup>();
        services.AddScoped<GymApp.Modules.Scheduling.Application.Queries.GetSessions.DeskSessionView>();
        services.AddScoped<IUserDataProvider, GymApp.Modules.Scheduling.Application.Services.UserDataProvider>();
        services.AddScoped<IUserDataEraser, Services.SchedulingUserDataEraser>();

        services.AddMediatR(cfg =>
        {
            cfg.RegisterServicesFromAssembly(typeof(GymApp.Modules.Scheduling.Application.Contracts.ISessionPackageService).Assembly);
            cfg.AddOpenBehavior(typeof(ValidationBehavior<,>));
        });

        services.AddValidatorsFromAssembly(
            typeof(GymApp.Modules.Scheduling.Application.Contracts.ISessionPackageService).Assembly,
            includeInternalTypes: true);

        return services;
    }
}
