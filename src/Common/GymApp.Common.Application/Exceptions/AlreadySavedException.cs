namespace GymApp.Common.Application.Exceptions;

/// <summary>
/// Saving was refused because a row with the same id is there already: another request saved it a
/// moment earlier. Nothing of this request was kept. See <see cref="Messaging.SameMoment"/>.
/// </summary>
public sealed class AlreadySavedException(Exception inner)
    : Exception("A row with this id is already saved.", inner);
