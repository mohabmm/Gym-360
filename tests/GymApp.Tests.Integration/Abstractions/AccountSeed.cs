using GymApp.Modules.Identity.Application.Abstractions;
using GymApp.Modules.Identity.Application.Contracts;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.Repositories;
using GymApp.Modules.Identity.Domain.ValueObjects;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.Abstractions;

/// <summary>Real accounts that can sign in, written the way the product writes them.</summary>
internal static class AccountSeed
{
    public const string Password = "StrongP@ss123!";

    public static string NewPhone() => $"+2010{Random.Shared.Next(10000000, 99999999)}";

    /// <summary>An active account; <paramref name="arrange"/> links it to a gym, an owner record, and so on.</summary>
    public static async Task<User> CreateAsync(IServiceProvider services, UserRole role, Action<User>? arrange = null)
    {
        using var scope = services.CreateScope();
        var sp = scope.ServiceProvider;
        var user = User.Create(new NewUserDetails
        {
            Email = Email.Create($"{role}-{Guid.NewGuid():N}@test.local").Value,
            PhoneNumber = PhoneNumber.Create(NewPhone()).Value,
            PasswordHash = sp.GetRequiredService<IPasswordHasher>().Hash(Password),
            FirstName = "Mona",
            LastName = "Adel",
            Gender = Gender.Female,
        }, role);
        user.Activate();
        arrange?.Invoke(user);

        await sp.GetRequiredService<IUserRepository>().AddAsync(user);
        await sp.GetRequiredService<IIdentityUnitOfWork>().SaveChangesAsync();
        return user;
    }

    /// <summary>The account as it is in the database now.</summary>
    public static async Task<User?> FindAsync(IServiceProvider services, Guid userId)
    {
        using var scope = services.CreateScope();
        return await scope.ServiceProvider.GetRequiredService<IUserRepository>().GetByIdAsync(userId);
    }
}
