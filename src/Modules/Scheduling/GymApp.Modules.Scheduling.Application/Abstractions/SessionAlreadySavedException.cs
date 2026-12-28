namespace GymApp.Modules.Scheduling.Application.Abstractions;

/// <summary>
/// Saving a new session was refused because one with the same id is there already: another copy of
/// the same request was saved a moment earlier. Nothing of this request was kept.
/// </summary>
public sealed class SessionAlreadySavedException(Exception inner)
    : Exception("A session with this id is already saved.", inner);
