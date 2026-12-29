using GymApp.Common.Application.Messaging;

namespace GymApp.Modules.Scheduling.Application.Queries.GetCoachSessionScope;

/// <summary>The trainer and member filters of a sessions list (GET /scheduling/sessions).</summary>
public sealed record SessionListScope(Guid? TrainerId, Guid? MemberId)
{
    /// <summary>
    /// What a member may list: their own sessions and nothing else. The list used to keep the
    /// trainerId / memberId a member asked for, so a member could read any other member's
    /// sessions or a coach's whole client list by id.
    /// </summary>
    public static SessionListScope OwnSessionsOfMember(Guid memberId) => new(null, memberId);
}

/// <summary>
/// What a coach may list out of the filters they asked for. The list used to hand any signed-in
/// coach any member's or any other coach's sessions. Now a coach gets:
/// a member's sessions (memberId alone) only when that member is their own client, and only the ones
/// they gave themselves once the member has moved to another coach;
/// in every other case their own sessions, whatever trainerId they asked for.
/// </summary>
public sealed record GetCoachSessionScopeQuery(Guid CoachId, Guid GymId, SessionListScope Asked)
    : IQuery<SessionListScope>;
