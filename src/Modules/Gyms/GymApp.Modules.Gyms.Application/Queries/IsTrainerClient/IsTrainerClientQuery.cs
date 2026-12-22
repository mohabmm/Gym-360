using GymApp.Common.Application.Messaging;

namespace GymApp.Modules.Gyms.Application.Queries.IsTrainerClient;

/// <summary>
/// True when the member is one of this coach's clients at the gym: a session package with the
/// coach, active or finished (see <c>ITrainerAssignmentLookup.IsClientOfTrainerAsync</c>).
/// Gates the coach's access to a member's card, notes and intake form.
/// </summary>
public sealed record IsTrainerClientQuery(Guid GymId, Guid TrainerId, Guid MemberId) : IQuery<bool>;
