using GymApp.Common.Infrastructure.Outbox;
using FluentValidation;
using GymApp.Common.Application.Abstractions;
using GymApp.Modules.Identity.Shared;
using GymApp.Common.Application.Behaviors;
using GymApp.Common.Infrastructure.Interceptors;
using GymApp.Modules.Identity.Application.Abstractions;
using GymApp.Modules.Identity.Application.Contracts;
using GymApp.Modules.Identity.Application.Services;
using GymApp.Modules.Identity.Domain.Repositories;
using GymApp.Modules.Identity.Infrastructure.Persistence;
using GymApp.Modules.Identity.Infrastructure.Persistence.Repositories;
using GymApp.Modules.Identity.Infrastructure.Services;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Modules.Identity.Infrastructure;

public static class IdentityModuleRegistration
{
    public static IServiceCollection AddIdentityModule(
        this IServiceCollection services,
        IConfiguration configuration)
    {
        // Register DbContext
        services.AddDbContext<IdentityDbContext>((sp, options) =>
        {
            options.UseSqlServer(configuration.GetConnectionString("Database"));

            options.AddInterceptors(
                sp.GetRequiredService<ConvertDomainEventsToOutboxMessagesInterceptor>());
        });

        // Register IIdentityUnitOfWork scoped to IdentityDbContext
        services.AddScoped<IIdentityUnitOfWork>(sp => sp.GetRequiredService<IdentityDbContext>());
        services.AddScoped<IAccountsOutbox>(sp => sp.GetRequiredService<IdentityDbContext>());

        // Register repositories
        services.AddScoped<IUserRepository, UserRepository>();
        services.AddScoped<IUserConsentRepository, UserConsentRepository>();
        services.AddScoped<IOtpCodeRepository, OtpCodeRepository>();
        services.AddScoped<IPlatformSettingsRepository, PlatformSettingsRepository>();

        services.AddIdentityServices();

        // Register MediatR handlers from Application assembly.
        // Pipeline behaviors are added per-module because MediatR's open behaviors only
        // apply to handlers registered in the same AddMediatR call.
        services.AddMediatR(cfg =>
        {
            cfg.RegisterServicesFromAssembly(typeof(Application.Contracts.IJwtTokenService).Assembly);
            cfg.AddOpenBehavior(typeof(ValidationBehavior<,>));
        });

        // Register FluentValidation validators from Application assembly
        services.AddValidatorsFromAssembly(
            typeof(Application.Contracts.IJwtTokenService).Assembly,
            includeInternalTypes: true);

        return services;
    }

    private static void AddIdentityServices(this IServiceCollection services)
    {
        services.AddScoped<IPasswordHasher, PasswordHasher>();
        services.AddScoped<Application.Contracts.IJwtTokenService, IdentityJwtTokenService>();
        services.AddSingleton<SignInTries.RedisTryStore>();
        services.AddSingleton<SignInTries.MemoryTryStore>();
        services.AddSingleton<ISignInTries, SignInTries.WrongPasswordTries>();
        services.AddScoped<IOtpSender, OtpSender>();
        services.AddScoped<IDataExportService, DataExportService>();
        services.AddScoped<IUserDataProvider, GymApp.Modules.Identity.Application.Services.UserDataProvider>();
        services.AddScoped<IGymMemberLookup, GymMemberLookup>();
        services.AddScoped<IImportedMemberCheck, ImportedMemberCheck>();
        services.AddScoped<IUserDisplayLookup, UserDisplayLookup>();
        services.AddScoped<IUserProfileLookup, UserProfileLookup>();
        services.AddScoped<IUserProfileUpdater, Application.Services.UserProfileUpdater>();
        services.AddScoped<UserAccessGuard>();
        services.AddScoped<IUserAccessGuard>(sp => sp.GetRequiredService<UserAccessGuard>());
        services.AddScoped<Application.Abstractions.IUserLockoutCache>(sp => sp.GetRequiredService<UserAccessGuard>());
        services.AddScoped<IGymJobs, GymJobs>();
        services.AddScoped<IGymOwnerLookup, GymOwnerLookup>();
        services.AddScoped<Application.Abstractions.IUserDataPurger, UserDataPurger>();
        services.AddScoped<IUserDataEraser, ProfilePhotoEraser>();
        services.AddScoped<IFormerGymLookup, FormerGymLookup>();
        services.AddScoped<Application.Queries.GetProfile.AssignedTrainerResolver>();
        services.AddScoped<Application.Commands.Login.LoginUserResponseBuilder>();
        services.AddScoped<Application.Commands.Login.LoginAuthenticator>();
        services.AddScoped<Application.Services.RemovedCoachGate>();
        services.AddScoped<Application.Services.FirstPasswordPolicy>();
        services.AddScoped<Application.Services.FirstPasswordIssuer>();
        services.AddScoped<Application.Services.FirstPasswordHandOver>();
        services.AddScoped<Application.Services.TrainerEnrolment>();
        services.AddScoped<Application.Services.LivingAccount>();
        services.AddScoped<Application.Services.PasswordReach>();
        services.AddScoped<Application.Services.SessionUserResponses>();
        services.AddScoped<Application.Contracts.ICoachGymStanding, CoachGymStanding>();
    }
}
