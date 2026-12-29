namespace GymApp.Modules.Scheduling.Application.DTOs;

/// <summary>A session that was recorded and stopped counting. It stays in every list, marked with this.</summary>
/// <param name="ByCoach">The coach undid his own record; otherwise somebody at the desk did it.</param>
/// <param name="AfterObjection">The member said it was not theirs and the desk agreed.</param>
/// <param name="Reason">What the desk wrote, or the member's own words after an objection. Not sent to the member.</param>
/// <param name="ByName">Only the desk sees the name.</param>
public sealed record SessionTakenBackDto(DateTime? At, bool ByCoach, bool AfterObjection, string? Reason = null, string? ByName = null);
