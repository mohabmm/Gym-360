using GymApp.Common.Application.Tenancy;
using GymApp.Common.Infrastructure.Tenancy.Registry;
using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Modules.Gyms.Domain.ValueObjects;
using GymApp.Modules.Gyms.Infrastructure.Data;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.Abstractions;

/// <summary>Gyms written straight to the database, for tests that are not about creating one.</summary>
internal static class GymSeed
{
    public static GymDetails Details(string? name = null) => new()
    {
        Name = name ?? $"Test Gym {Guid.NewGuid():N}",
        Description = null,
        Address = new Address("Street", "Cairo", "Cairo", "Egypt", "11111"),
        ContactInfo = new ContactInfo("gym@test.com", "+201234567890"),
        GymCode = GymCode.Generate()
    };

    /// <summary>An approved gym; <paramref name="arrange"/> adds people to it or moves its state on.</summary>
    public static async Task<Gym> ActiveGymAsync(IServiceProvider services, Action<Gym>? arrange = null)
    {
        var gym = Gym.Create(Guid.NewGuid(), Details());
        gym.Approve();
        arrange?.Invoke(gym);
        await SaveAsync(services, gym);
        return gym;
    }

    /// <summary>An approved gym under an id the test already uses, with these members in it.</summary>
    public static async Task WithMembersAsync(IServiceProvider services, Guid gymId, params Guid[] members)
    {
        var gym = Gym.Create(Guid.NewGuid(), Details());
        gym.Approve();
        using var scope = services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<GymsDbContext>();
        db.Entry(gym).Property(g => g.Id).CurrentValue = gymId;
        foreach (var member in members)
            gym.AddMember(new MemberId(member));
        db.Add(gym);
        await db.SaveChangesAsync();
    }

    /// <summary>A row in the registry of all gyms, which sign-in and the admin panel read.</summary>
    public static async Task<GymRegistration> RegisterAsync(
        IServiceProvider services, Guid ownerId, Guid? gymId = null, string? code = null)
    {
        var id = gymId ?? Guid.NewGuid();
        var registration = new GymRegistration
        {
            GymId = id,
            OwnerId = ownerId,
            Name = $"Gym {id:N}",
            Slug = id.ToString("N"),
            SchemaPrefix = $"g{Random.Shared.Next(100_000_000, 999_999_999)}",
            Status = "Active",
            CreatedAt = DateTime.UtcNow,
            GymCode = code
        };
        using var scope = services.CreateScope();
        var registry = scope.ServiceProvider.GetRequiredService<TenantRegistryDbContext>();
        registry.Gyms.Add(registration);
        await registry.SaveChangesAsync();
        return registration;
    }

    public static async Task SaveAsync(IServiceProvider services, params object[] rows)
    {
        using var scope = services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<GymsDbContext>();
        db.AddRange(rows);
        await db.SaveChangesAsync();
    }
}
