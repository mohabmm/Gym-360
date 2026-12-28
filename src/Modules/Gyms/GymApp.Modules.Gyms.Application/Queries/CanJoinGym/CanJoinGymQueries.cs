using GymApp.Common.Application.Messaging;

namespace GymApp.Modules.Gyms.Application.Queries.CanJoinGym;

/// <summary>
/// Whether the gym's plan has room for one more member. Asked before the account is made: an account
/// made first stays behind when the gym then refuses it, and its phone and email cannot be used again.
/// </summary>
public sealed record CanAddMemberQuery(Guid GymId) : IQuery<bool>;

/// <summary>The same for a new staff account, with the job it is to have at the gym.</summary>
public sealed record CanAddStaffQuery(Guid GymId, string Role) : IQuery<bool>;
