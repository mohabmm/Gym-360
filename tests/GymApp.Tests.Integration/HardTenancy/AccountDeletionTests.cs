using GymApp.Common.Application.Media;
using GymApp.Common.Application.Tenancy;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Infrastructure.Data;
using GymApp.Modules.Identity.Application.Abstractions;
using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.Enums;
using GymApp.Modules.Scheduling.Domain.ValueObjects;
using GymApp.Modules.Scheduling.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.HardTenancy;

/// <summary>A deleted person must be gone from every gym's own tables, and nobody else with them.</summary>
public sealed class AccountDeletionTests : HardTenancyTest
{
    public AccountDeletionTests(HardTenancyWebAppFactory factory) : base(factory) { }

    private async Task DeleteDataOfAsync(Guid user)
    {
        using var scope = Factory.Services.CreateScope();
        await scope.ServiceProvider.GetRequiredService<IUserDataPurger>().PurgeAsync(user);
    }

    private static SessionSchedule In(int days) =>
        new(DateOnly.FromDateTime(DateTime.UtcNow).AddDays(days), new TimeOnly(10, 0), 60);

    private static Session Booked(GymRegistration gym, Guid coach, int inDays) => Session.Create(
        new SessionParticipants(gym.GymId, coach, Guid.NewGuid()), In(inDays), SessionType.PersonalTraining);

    private async Task SaveAsync(GymRegistration gym, params object[] records)
    {
        using var scope = Factory.ScopeFor(gym);
        var scheduling = scope.ServiceProvider.GetRequiredService<SchedulingDbContext>();
        scheduling.AddRange(records);
        await scheduling.SaveChangesAsync();
    }

    private async Task<Dictionary<Guid, SessionStatus>> SessionsAsync(GymRegistration gym)
    {
        using var scope = Factory.ScopeFor(gym);
        return await scope.ServiceProvider.GetRequiredService<SchedulingDbContext>().Sessions
            .ToDictionaryAsync(s => s.Id, s => s.Status);
    }

    // The cancellation was made on copies the database never saw: members kept a booking with nobody.
    [Fact]
    public async Task A_deleted_coachs_coming_sessions_are_cancelled_and_the_members_keep_their_history()
    {
        await OpenGymAsync();
        var (gym, coach) = (await OpenGymAsync(), Guid.NewGuid());
        var (coming, otherCoachs) = (Booked(gym, coach, 3), Booked(gym, Guid.NewGuid(), 3));
        var trained = Session.LogCompleted(new SessionParticipants(gym.GymId, coach, Guid.NewGuid()), In(-3), notes: null);
        await SaveAsync(gym, coming, otherCoachs, trained, TrainerAvailability.Create(coach, gym.GymId));

        await DeleteDataOfAsync(coach);

        (await SessionsAsync(gym)).Should().BeEquivalentTo(new Dictionary<Guid, SessionStatus>
        {
            [coming.Id] = SessionStatus.CancelledByTrainer,
            [otherCoachs.Id] = SessionStatus.Pending,
            [trained.Id] = SessionStatus.Completed,
        });
        (await ScalarAsync($"SELECT COUNT(*) FROM {gym.SchemaPrefix}_scheduling.trainer_availabilities")).Should().Be(0);
    }

    [Fact]
    public async Task A_deleted_members_sessions_recordings_and_requests_go_and_the_gyms_money_stays()
    {
        var gym = await OpenGymAsync();
        var package = BillingRecords.Package(gym);
        var theirs = Session.LogCompleted(new SessionParticipants(gym.GymId, package.TrainerId, package.MemberId), In(-1), notes: null);
        var someoneElses = Session.LogCompleted(new SessionParticipants(gym.GymId, package.TrainerId, Guid.NewGuid()), In(-1), notes: null);
        var audio = Factory.Services.GetRequiredService<IAudioStorage>();
        using var recording = new MemoryStream(new byte[] { 0, 0, 0, 0x18, 0x66, 0x74, 0x79, 0x70, 0x4D, 0x34, 0x41, 0x20, 0, 0, 0, 0 });
        var key = (await audio.SaveAsync(new MediaUpload(gym.GymId, "voice-notes", recording))).Value.Key;
        await SaveAsync(gym, theirs, someoneElses, SessionVoiceNote.Create(theirs, new VoiceRecording(key, "audio/mp4", 5)));
        await Factory.SaveAsync(gym, package, PackageInterest.ForPackage(package, DateTime.UtcNow), PackageInterest.ForPackage(BillingRecords.Package(gym), DateTime.UtcNow));

        await DeleteDataOfAsync(package.MemberId);

        (await SessionsAsync(gym)).Keys.Should().Equal(someoneElses.Id);
        (await audio.OpenAsync(key)).Should().BeNull();
        using var scope = Factory.ScopeFor(gym);
        var billing = scope.ServiceProvider.GetRequiredService<BillingDbContext>();
        (await billing.PackageInterests.Select(i => i.MemberId).ToListAsync()).Should().ContainSingle().Which.Should().NotBe(package.MemberId);
        (await billing.SessionPackages.CountAsync()).Should().Be(1, "what was sold is a money record");
    }
}
