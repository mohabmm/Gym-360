using GymApp.Common.Domain;

namespace GymApp.Modules.Progress.Domain.DomainEvents;

/// <summary>The member set or changed their goal or its date themselves.</summary>
public sealed record MemberChangedGoalDomainEvent(Guid MemberId, Guid GymId) : IDomainEvent;
