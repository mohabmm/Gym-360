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

    public static async Task SaveAsync(IServiceProvider services, params object[] rows)
    {
        using var scope = services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<GymsDbContext>();
        db.AddRange(rows);
        await db.SaveChangesAsync();
    }
}
