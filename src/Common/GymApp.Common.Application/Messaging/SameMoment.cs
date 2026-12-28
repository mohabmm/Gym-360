using GymApp.Common.Application.Exceptions;

namespace GymApp.Common.Application.Messaging;

/// <summary>
/// Requests that arrive at the same moment all pass the "is it there already?" check before any of
/// them is saved. The one that lost starts again, and now sees what the other one saved.
/// </summary>
public static class SameMoment
{
    private const int MostTries = 10;

    public static async Task<T> RunAsync<T>(Func<Task<T>> attempt)
    {
        for (var tries = 1; ; tries++)
        {
            try
            {
                return await attempt();
            }
            catch (AlreadySavedException) when (tries < MostTries)
            {
                // Someone else was first: look again.
            }
        }
    }
}
