using GymApp.Common.Application.Tenancy;
using GymApp.Modules.Gyms.Domain.ValueObjects;
using GymApp.Modules.Gyms.Infrastructure.Data;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.ValueObjects;
using GymApp.Modules.Scheduling.Infrastructure.Persistence;
using GymApp.Tests.Integration.Abstractions;
using GymApp.Tests.Integration.HardTenancy;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.Access;

/// <summary>The people of one gym: an owner, two coaches and two members. The first coach trains the first member.</summary>
internal sealed record BusyGym(GymRegistration Gym, Guid Owner)
{
    public Guid Id => Gym.GymId;
    public Guid Coach { get; private init; }
    public Guid OtherCoach { get; private init; }
    public Guid Member { get; private init; }
    public string MemberPhone { get; private init; } = "";
    public Guid OtherMember { get; private init; }
    public Guid SessionId { get; private set; }

    public static async Task<BusyGym> FillAsync(HardTenancyWebAppFactory factory, GymRegistration gym)
    {
        async Task<Guid> PersonAsync(UserRole role) => (await AccountSeed.CreateAsync(factory.Services, role)).Id;
        var member = await AccountSeed.CreateAsync(factory.Services, UserRole.Trainee);
        var people = new BusyGym(gym, gym.OwnerId)
        {
            Coach = await PersonAsync(UserRole.Trainer), OtherCoach = await PersonAsync(UserRole.Trainer),
            Member = member.Id, MemberPhone = member.PhoneNumber.Value, OtherMember = await PersonAsync(UserRole.Trainee),
        };
        await people.JoinAsync(factory);
        await people.TrainAndPayAsync(factory);
        return people;
    }

    private async Task JoinAsync(HardTenancyWebAppFactory factory)
    {
        using var scope = factory.ScopeFor(Gym);
        var gyms = scope.ServiceProvider.GetRequiredService<GymsDbContext>();
        var gym = await gyms.Gyms.SingleAsync(open => open.Id == Id);
        foreach (var trainer in new[] { Coach, OtherCoach })
            gym.AddTrainer(new TrainerId(trainer));
        foreach (var trainee in new[] { Member, OtherMember })
            gym.AddMember(new MemberId(trainee));
        await gyms.SaveChangesAsync();
    }

    private async Task TrainAndPayAsync(HardTenancyWebAppFactory factory)
    {
        using var scope = factory.ScopeFor(Gym);
        var trained = Session.LogCompleted(
            new SessionParticipants(Id, Coach, Member), new SessionSchedule(DateOnly.FromDateTime(DateTime.UtcNow).AddDays(-1), new TimeOnly(18, 0), 60), "Legs");
        var scheduling = scope.ServiceProvider.GetRequiredService<SchedulingDbContext>();
        scheduling.Add(trained);
        await scheduling.SaveChangesAsync();
        SessionId = trained.Id;
        await CoachClientSeed.AssignPackageAsync(scope.ServiceProvider, new CoachClientSeed.CoachClient(Id, Coach, Member));
        await factory.SaveAsync(Gym, BillingRecords.Payment(Gym, 1200m));
    }
}
