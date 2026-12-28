using System.Text.Json;
using GymApp.Modules.Billing.Shared;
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

    private readonly SchedulingDbContext _dbContext;
    private readonly ITrainerAssignmentLookup _clients;
    private readonly IRemovedTrainerLookup _removedCoaches;

    public SessionPackageService(
        SchedulingDbContext dbContext, ITrainerAssignmentLookup clients, IRemovedTrainerLookup removedCoaches)
    {
        _dbContext = dbContext;
        _clients = clients;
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
        var (gymId, trainerId, memberId) = pair;
        var remaining = await _dbContext.SessionPackages
            .AsNoTracking()
            .Where(p => p.MemberId == memberId
                        && p.TrainerId == trainerId
                        && p.GymId == gymId
                        && p.Status == "Active")
            .Select(p => p.RemainingSessions)
            .ToListAsync(cancellationToken);

        if (remaining.Count == 0 || !await AreStillInTheGymAsync(pair, cancellationToken))
            return null;

        var waiting = await CountRecordedNotYetTakenOffAsync(pair, cancellationToken);
        return Math.Max(0, remaining.Sum() - waiting);
    }

    // The gym may remove a member who still has sessions left, or the coach, whose phone stays signed in
    // for up to an hour.
    private async Task<bool> AreStillInTheGymAsync(SessionParticipants pair, CancellationToken cancellationToken) =>
        !await _removedCoaches.IsRemovedAsync(pair.GymId, pair.TrainerId, cancellationToken) &&
        (await _clients.GetClientsForTrainerAsync(pair.TrainerId, pair.GymId, cancellationToken)).Contains(pair.MemberId);

    /// <summary>
    /// Billing takes a recorded session off the package a few seconds later, when the outbox delivers
    /// it. Until then the package still shows the old count, so a coach recording the day's sessions
    /// one after the other read the same number each time and could go past the last one bought.
    /// </summary>
    private async Task<int> CountRecordedNotYetTakenOffAsync(
        SessionParticipants pair, CancellationToken cancellationToken)
    {
        var (member, trainer) = (pair.MemberId.ToString(), pair.TrainerId.ToString());
        var undelivered = await _dbContext.OutboxMessages
            .AsNoTracking()
            .Where(m => m.ProcessedOnUtc == null && m.Type == nameof(SessionCompletedIntegrationEvent))
            .Where(m => m.Content.Contains(member) && m.Content.Contains(trainer))
            .Select(m => m.Content)
            .ToListAsync(cancellationToken);
        if (undelivered.Count == 0)
            return 0;

        var sessionIds = undelivered.Select(SessionIdOf).ToList();
        var takenOff = await _dbContext.PackageUsages
            .Where(u => sessionIds.Contains(u.SessionId))
            .Select(u => u.SessionId)
            .Distinct()
            .CountAsync(cancellationToken);
        return sessionIds.Count - takenOff;
    }

    private static Guid SessionIdOf(string sessionCompleted)
    {
        using var json = JsonDocument.Parse(sessionCompleted);
        return json.RootElement.GetProperty(nameof(SessionCompletedIntegrationEvent.SessionId)).GetGuid();
    }
}
