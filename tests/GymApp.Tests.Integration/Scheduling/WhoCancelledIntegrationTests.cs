using System.Net;
using GymApp.Common.Application.Time;
using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.Enums;
using GymApp.Modules.Scheduling.Domain.ValueObjects;
using GymApp.Modules.Scheduling.Infrastructure.Persistence;
using GymApp.Tests.Integration.Abstractions;
using Microsoft.EntityFrameworkCore;

namespace GymApp.Tests.Integration.Scheduling;

/// <summary>
/// A session cancelled too late costs the member one of their sessions, but only when the member is
/// the one who cancelled. The phone says who cancels; the server believes only the desk.
/// </summary>
public sealed class WhoCancelledIntegrationTests : BaseIntegrationTest
{
    private readonly Guid _gym = Guid.NewGuid();
    private readonly Dictionary<Who, Guid> _people = new() { [Who.Member] = Guid.NewGuid(), [Who.Coach] = Guid.NewGuid(), [Who.Desk] = Guid.NewGuid() };

    public WhoCancelledIntegrationTests(IntegrationTestWebAppFactory factory) : base(factory) { }

    public enum Who { Member, Coach, Desk }

    /// <summary>A session the coach accepted, five hours from now: inside the 24 hours that count as late.</summary>
    private async Task<Guid> SessionTodayAsync()
    {
        var start = DateTime.UtcNow.AddHours(5);
        var day = GymCalendar.LocalDate(start);
        var time = TimeOnly.FromTimeSpan(start - GymCalendar.StartOfDayUtc(day));
        var session = Session.Create(
            new SessionParticipants(_gym, _people[Who.Coach], _people[Who.Member]), new SessionSchedule(day, time, 60), SessionType.PersonalTraining);
        session.Confirm(DateTime.UtcNow).IsSuccess.Should().BeTrue();
        var scheduling = GetService<SchedulingDbContext>();
        scheduling.Add(session);
        await scheduling.SaveChangesAsync();
        return session.Id;
    }

    private HttpClient AppOf(Who who) => who switch
    {
        Who.Member => CreateTraineeClient(_people[who], _gym),
        Who.Coach => CreateTrainerClient(_people[who], _gym),
        _ => CreateStaffClient(_people[who], _gym),
    };

    [Theory]
    [InlineData(Who.Member, Who.Member, SessionStatus.LateCancelled)]
    [InlineData(Who.Member, Who.Coach, SessionStatus.LateCancelled)] // saying "the coach did it" does not save the session
    [InlineData(Who.Desk, Who.Member, SessionStatus.LateCancelled)]
    [InlineData(Who.Desk, Who.Coach, SessionStatus.CancelledByTrainer)]
    [InlineData(Who.Coach, Who.Member, SessionStatus.CancelledByTrainer)] // nor can the coach put it on the member
    public async Task A_late_cancel_counts_against_the_member_only_when_it_was_theirs(Who presses, Who isNamed, SessionStatus expected)
    {
        var session = await SessionTodayAsync();
        var cancel = $"api/v1/scheduling/sessions/{session}/cancel";

        await AppOf(presses).PostAsync(cancel, new { cancelledBy = _people[isNamed], reason = "sick" }).ShouldBeAsync(HttpStatusCode.NoContent);

        (await GetService<SchedulingDbContext>().Sessions.AsNoTracking().SingleAsync(s => s.Id == session)).Status.Should().Be(expected);
        (await AppOf(presses).PostAsync(cancel, new { cancelledBy = _people[isNamed], reason = "again" })).IsSuccessStatusCode.Should().BeFalse("it is cancelled already");
    }
}
