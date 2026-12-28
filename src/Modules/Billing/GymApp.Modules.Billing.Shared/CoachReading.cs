namespace GymApp.Modules.Billing.Shared;

/// <summary>A coach and the member whose records they open, in one gym.</summary>
public sealed record CoachedMember(Guid TrainerId, Guid GymId, Guid MemberId);

public static class CoachReading
{
    /// <summary>
    /// May the coach read what this member reached? Yes while the member has an active package with
    /// them, and after it is finished (the coach's list of finished packages opens the member, to
    /// talk about the next one) for as long as no other coach has taken over. Changing anything
    /// still needs an active package.
    /// </summary>
    public static async Task<bool> MayReadAsync(
        this ITrainerAssignmentLookup assignments, CoachedMember pair, CancellationToken cancellationToken = default)
    {
        var (trainerId, gymId, memberId) = pair;
        if ((await assignments.GetClientsForTrainerAsync(trainerId, gymId, cancellationToken)).Contains(memberId))
            return true;

        var coachedNow = await assignments.GetAssignedTrainersAsync(memberId, new[] { gymId }, cancellationToken);
        return !coachedNow.ContainsKey(gymId)
            && await assignments.IsClientOfTrainerAsync(trainerId, gymId, memberId, cancellationToken);
    }
}
