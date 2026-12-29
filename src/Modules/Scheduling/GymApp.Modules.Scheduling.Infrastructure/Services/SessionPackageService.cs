using System.Text.Json;
using GymApp.Modules.Gyms.Shared;
using GymApp.Modules.Scheduling.Application.Contracts;
using GymApp.Modules.Scheduling.Domain.Enums;
using GymApp.Modules.Scheduling.Domain.ValueObjects;
using GymApp.Modules.Scheduling.Infrastructure.Persistence;
using GymApp.Modules.Scheduling.IntegrationEvents;
using Microsoft.EntityFrameworkCore;

namespace GymApp.Modules.Scheduling.Infrastructure.Services;

internal sealed class SessionPackageService : ISessionPackageService
{
    private static readonly SessionStatus[] PendingStatuses =
    {
        SessionStatus.Pending,
        SessionStatus.Confirmed,
        SessionStatus.InProgress
    };

    /// <summary>Billing's word for "given back" in the package's history.</summary>
    private const string ReturnedUsage = "Reversed";

    /// <summary>How often the sessions left are read when Billing keeps changing them meanwhile.</summary>
    private const int MostReads = 5;

    private readonly SchedulingDbContext _dbContext;
    private readonly IGymMembershipChecker _members;
    private readonly IRemovedTrainerLookup _removedCoaches;

    public SessionPackageService(
        SchedulingDbContext dbContext, IGymMembershipChecker members, IRemovedTrainerLookup removedCoaches)
    {
        _dbContext = dbContext;
        _members = members;
        _removedCoaches = removedCoaches;
    }

    public async Task<SessionPackageStatusDto?> GetPackageStatusAsync(
        Guid packageId,
        CancellationToken cancellationToken = default)
    {
        var package = await _dbContext.SessionPackages
            .AsNoTracking()
            .FirstOrDefaultAsync(p => p.Id == packageId, cancellationToken);

        if (package is null)
            return null;

        return new SessionPackageStatusDto(
            package.Id,
            package.MemberId,
            package.Status,
            package.ExpiresAt);
    }

    public async Task<int> GetBookableSessionsAsync(
        MemberInGym member,
        CancellationToken cancellationToken = default)
    {
        var (gymId, memberId) = member;
        var totalRemaining = await _dbContext.SessionPackages
            .AsNoTracking()
            .Where(p => p.MemberId == memberId
                        && p.GymId == gymId
                        && p.Status == "Active")
            .SumAsync(p => (int?)p.RemainingSessions, cancellationToken) ?? 0;

        var pendingBookings = await _dbContext.Sessions
            .AsNoTracking()
            .Where(s => s.MemberId == memberId
                        && s.GymId == gymId
                        && PendingStatuses.Contains(s.Status))
            .CountAsync(cancellationToken);

        var bookable = totalRemaining - pendingBookings;
        return bookable < 0 ? 0 : bookable;
    }

    public async Task<int?> GetRemainingWithTrainerAsync(
        SessionParticipants pair,
        CancellationToken cancellationToken = default)
    {
        var packages = await LeftInEachPackageAsync(pair, cancellationToken);
        for (var tries = 1; ; tries++)
        {
            var goingBack = await CountTakenBackNotYetReturnedAsync(pair, cancellationToken);
            if (packages.Count + goingBack == 0 || !await AreStillInTheGymAsync(pair, cancellationToken))
                return null;

            var waiting = await CountRecordedNotYetTakenOffAsync(pair, cancellationToken);
            var now = await LeftInEachPackageAsync(pair, cancellationToken);
            if (tries == MostReads || now.SequenceEqual(packages))
                return Math.Max(0, now.Sum() + goingBack - waiting);

            // Billing took a session off (or gave one back) between these reads: the count from before
            // it and the list from after it do not belong together, and the coach read one too many.
            packages = now;
        }
    }

    private async Task<IReadOnlyList<int>> LeftInEachPackageAsync(SessionParticipants pair, CancellationToken cancellationToken)
    {
        var (gymId, trainerId, memberId) = pair;
        return await _dbContext.SessionPackages
            .AsNoTracking()
            .Where(p => p.MemberId == memberId
                        && p.TrainerId == trainerId
                        && p.GymId == gymId
                        && p.Status == "Active")
            .OrderBy(p => p.Id)
            .Select(p => p.RemainingSessions)
            .ToListAsync(cancellationToken);
    }

    // The gym may remove a member who still has sessions left, or the coach, whose phone stays signed in
    // for up to an hour.
    private async Task<bool> AreStillInTheGymAsync(SessionParticipants pair, CancellationToken cancellationToken) =>
        !await _removedCoaches.IsRemovedAsync(pair.GymId, pair.TrainerId, cancellationToken) &&
        (await _members.GetMemberIdsAsync(pair.GymId, cancellationToken)).Contains(pair.MemberId);

    /// <summary>
    /// Billing takes a recorded session off the package a few seconds later, when the outbox delivers
    /// it. Until then the package still shows the old count, so a coach recording the day's sessions
    /// one after the other read the same number each time and could go past the last one bought.
    /// </summary>
    private async Task<int> CountRecordedNotYetTakenOffAsync(
        SessionParticipants pair, CancellationToken cancellationToken)
    {
        var recorded = await UndeliveredSessionsAsync(nameof(SessionCompletedIntegrationEvent), pair, cancellationToken);
        if (recorded.Count == 0)
            return 0;

        var takenOff = await _dbContext.PackageUsages
            .Where(u => recorded.Contains(u.SessionId))
            .Select(u => u.SessionId)
            .Distinct()
            .ToListAsync(cancellationToken);
        var takenBack = await _dbContext.Sessions
            .Where(s => recorded.Contains(s.Id) && s.MemberConfirmation == MemberConfirmationStatus.Reversed)
            .Select(s => s.Id)
            .ToListAsync(cancellationToken);
        return recorded.Except(takenOff).Except(takenBack).Count();
    }

    /// <summary>
    /// The same wait on the way back: a coach who undoes a session and records it right at once must
    /// find it in the package, also when it was the last one.
    /// </summary>
    private async Task<int> CountTakenBackNotYetReturnedAsync(
        SessionParticipants pair, CancellationToken cancellationToken)
    {
        var undone = await UndeliveredSessionsAsync(nameof(SessionReversedIntegrationEvent), pair, cancellationToken);
        if (undone.Count == 0)
            return 0;

        var usages = await _dbContext.PackageUsages
            .Where(u => undone.Contains(u.SessionId))
            .Select(u => new { u.SessionId, u.UsageType })
            .ToListAsync(cancellationToken);
        return usages.GroupBy(u => u.SessionId).Count(session => session.All(u => u.UsageType != ReturnedUsage));
    }

    /// <summary>The sessions of this coach and client whose <paramref name="eventType"/> Billing has not heard yet.</summary>
    private async Task<IReadOnlyList<Guid>> UndeliveredSessionsAsync(
        string eventType, SessionParticipants pair, CancellationToken cancellationToken)
    {
        var (member, trainer) = (pair.MemberId.ToString(), pair.TrainerId.ToString());
        var undelivered = await _dbContext.OutboxMessages
            .AsNoTracking()
            .Where(m => m.ProcessedOnUtc == null && m.Type == eventType)
            .Where(m => m.Content.Contains(member) && m.Content.Contains(trainer))
            .Select(m => m.Content)
            .ToListAsync(cancellationToken);
        return undelivered.Select(SessionIdOf).ToList();
    }

    // Every session event names its session the same way.
    private static Guid SessionIdOf(string sessionEvent)
    {
        using var json = JsonDocument.Parse(sessionEvent);
        return json.RootElement.GetProperty(nameof(SessionCompletedIntegrationEvent.SessionId)).GetGuid();
    }
}
