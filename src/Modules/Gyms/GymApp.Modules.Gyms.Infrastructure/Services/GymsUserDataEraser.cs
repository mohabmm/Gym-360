using GymApp.Common.Application.Abstractions;
using GymApp.Modules.Gyms.Domain.ValueObjects;
using GymApp.Modules.Gyms.Infrastructure.Data;
using Microsoft.EntityFrameworkCore;

namespace GymApp.Modules.Gyms.Infrastructure.Services;

/// <summary>
/// Deletes the user's gym-side records and takes them off the gym's member and coach lists. Kept: classes they taught (gym schedule) and
/// data-import audit rows; check-ins they processed as staff lose the staff reference.
/// </summary>
internal sealed class GymsUserDataEraser : IUserDataEraser
{
    private readonly GymsDbContext _db;

    public GymsUserDataEraser(GymsDbContext db) => _db = db;

    public string ModuleName => "Gyms";

    public async Task<int> EraseAsync(Guid userId, CancellationToken cancellationToken = default)
    {
        var count = 0;
        count += await _db.CheckIns.Where(c => c.MemberId == userId).ExecuteDeleteAsync(cancellationToken);
        count += await _db.CheckIns.Where(c => c.StaffId == userId)
            .ExecuteUpdateAsync(s => s.SetProperty(c => c.StaffId, (Guid?)null), cancellationToken);
        count += await _db.ClassBookings.Where(b => b.MemberId == userId).ExecuteDeleteAsync(cancellationToken);
        count += await _db.GymMembers.Where(m => m.MemberId == userId).ExecuteDeleteAsync(cancellationToken);
        count += await _db.MemberNotes.Where(n => n.MemberId == userId).ExecuteDeleteAsync(cancellationToken);
        count += await _db.MemberOnboardings.Where(o => o.MemberId == userId).ExecuteDeleteAsync(cancellationToken);
        count += await _db.StaffRoles.Where(r => r.UserId == userId).ExecuteDeleteAsync(cancellationToken);
        count += await _db.TrainerRates.Where(r => r.TrainerId == userId).ExecuteDeleteAsync(cancellationToken);
        count += await _db.GymTrainerRequests.Where(r => r.TrainerId == userId).ExecuteDeleteAsync(cancellationToken);
        count += await LeaveRostersAsync(userId, cancellationToken);
        return count;
    }

    // The lists are JSON on the gym's own row. Someone left there shows as a member with no name
    // and still takes one of the places the gym pays for.
    private async Task<int> LeaveRostersAsync(Guid userId, CancellationToken cancellationToken)
    {
        var (member, trainer) = (new MemberId(userId), new TrainerId(userId));
        var gyms = (await _db.Gyms.ToListAsync(cancellationToken))
            .Where(g => g.MemberIds.Contains(member) || g.TrainerIds.Contains(trainer))
            .ToList();
        foreach (var gym in gyms)
        {
            gym.RemoveMember(member);
            gym.RemoveTrainer(trainer);
        }

        await _db.SaveChangesAsync(cancellationToken);
        return gyms.Count;
    }
}
