using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Modules.Gyms.Domain.Repositories;
using GymApp.Modules.Gyms.Domain.ValueObjects;

namespace GymApp.Tests.Application.Gyms;

internal static class GymSamples
{
    /// <summary>An open gym that the repository answers with.</summary>
    public static Gym HasOpenGym(this IGymRepository gyms)
    {
        var gym = Gym.Create(
            Guid.NewGuid(),
            new GymDetails
            {
                Name = "First Gym",
                Description = "New Cairo",
                Address = new Address("90th St", "Cairo", "Cairo", "Egypt", "11835"),
                ContactInfo = new ContactInfo("gym@example.com", "+201234567890"),
                GymCode = GymCode.Create("ABC123"),
            });
        gym.Approve();
        gyms.GetByIdAsync(gym.Id, Arg.Any<CancellationToken>()).Returns(gym);
        return gym;
    }

    public static string Outcome(this GymApp.Common.Domain.Result result) =>
        result.IsSuccess ? "ok" : result.Error.Code;
}
