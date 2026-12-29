using System.Collections.Concurrent;
using GymApp.Modules.Identity.Application.Common;

namespace GymApp.Modules.Identity.Infrastructure.SignInTries;

/// <summary>Keeps the count in the server itself while Redis cannot be reached.</summary>
internal sealed class MemoryTryStore : ITryStore
{
    private const int CleanUpAt = 10_000;

    private readonly ConcurrentDictionary<string, Account> _accounts = new();

    private sealed record Account(long Tries, DateTime LastTry, DateTime WaitUntil, DateTime TurnUntil);

    private static readonly Account Unknown = new(0, default, default, default);

    private Account Of(string account)
    {
        var known = _accounts.GetValueOrDefault(account, Unknown);
        return IsForgotten(known) ? Unknown : known;
    }

    private static bool IsForgotten(Account account) => account.LastTry + SignInWait.Remembered < DateTime.UtcNow;

    public Task<TimeSpan?> WaitLeftAsync(string account)
    {
        var left = Of(account).WaitUntil - DateTime.UtcNow;
        return Task.FromResult<TimeSpan?>(left > TimeSpan.Zero ? left : null);
    }

    public Task<long> CountAsync(string account) => Task.FromResult(Of(account).Tries);

    public Task<bool> TakeTurnAsync(string account)
    {
        var known = Of(account);
        return Task.FromResult(known.TurnUntil <= DateTime.UtcNow
            && _accounts.TryUpdate(account, known with { TurnUntil = DateTime.UtcNow.AddSeconds(1) }, known));
    }

    public Task<long> AddAsync(string account)
    {
        CleanUp();
        var now = DateTime.UtcNow;
        var added = _accounts.AddOrUpdate(
            account,
            _ => Unknown with { Tries = 1, LastTry = now },
            (_, known) => (IsForgotten(known) ? Unknown : known) with { Tries = (IsForgotten(known) ? 0 : known.Tries) + 1, LastTry = now });
        return Task.FromResult(added.Tries);
    }

    public Task WaitAsync(string account, TimeSpan duration)
    {
        var until = DateTime.UtcNow + duration;
        _accounts.AddOrUpdate(
            account, _ => Unknown with { LastTry = DateTime.UtcNow, WaitUntil = until }, (_, known) => known.WaitUntil > DateTime.UtcNow ? known : known with { WaitUntil = until });
        return Task.CompletedTask;
    }

    public Task ForgetAsync(string account)
    {
        _accounts.TryRemove(account, out _);
        return Task.CompletedTask;
    }

    // Made-up emails must not fill the server's memory.
    private void CleanUp()
    {
        if (_accounts.Count < CleanUpAt)
            return;

        foreach (var (account, known) in _accounts)
        {
            if (IsForgotten(known) || known.WaitUntil < DateTime.UtcNow)
                _accounts.TryRemove(account, out _);
        }
    }
}
