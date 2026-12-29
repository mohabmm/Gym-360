using System.Security.Cryptography;
using System.Text;
using GymApp.Modules.Identity.Application.Common;
using GymApp.Modules.Identity.Application.Contracts;
using Microsoft.Extensions.Logging;
using StackExchange.Redis;

namespace GymApp.Modules.Identity.Infrastructure.SignInTries;

/// <summary>
/// The count lives in Redis. While that is down nobody is kept out and nobody guesses freely either:
/// this server counts on its own.
/// </summary>
internal sealed class WrongPasswordTries : ISignInTries
{
    private static readonly TimeSpan OneMoment = TimeSpan.FromSeconds(1);

    private readonly RedisTryStore _redis;
    private readonly MemoryTryStore _memory;
    private readonly ILogger<WrongPasswordTries> _logger;

    public WrongPasswordTries(RedisTryStore redis, MemoryTryStore memory, ILogger<WrongPasswordTries> logger)
    {
        _redis = redis;
        _memory = memory;
        _logger = logger;
    }

    public Task<TimeSpan?> BeginAsync(string email, CancellationToken cancellationToken = default) =>
        InAsync(store => WaitFirstAsync(store, NameOf(email)));

    public Task WrongAsync(string email, CancellationToken cancellationToken = default) =>
        InAsync(async store =>
        {
            var account = NameOf(email);
            // Looked at before the wait began, and wrong after it: it neither counts nor starts the wait again.
            if (await store.WaitLeftAsync(account) is not null)
                return true;

            if (SignInWait.After(await store.AddAsync(account)) is { } wait)
                await store.WaitAsync(account, wait);
            return true;
        });

    public Task ForgetAsync(string email, CancellationToken cancellationToken = default) =>
        InAsync(async store =>
        {
            await store.ForgetAsync(NameOf(email));
            return true;
        });

    private static async Task<TimeSpan?> WaitFirstAsync(ITryStore store, string account)
    {
        if (await store.WaitLeftAsync(account) is { } left)
            return left;

        var isPastFreeTries = await store.CountAsync(account) >= SignInWait.FreeTries;
        return isPastFreeTries && !await store.TakeTurnAsync(account) ? OneMoment : null;
    }

    private async Task<T> InAsync<T>(Func<ITryStore, Task<T>> work)
    {
        try
        {
            return await work(_redis);
        }
        catch (Exception ex) when (ex is RedisException or TimeoutException or ObjectDisposedException)
        {
            _logger.LogWarning(ex, "Redis cannot be reached: wrong passwords are counted in this server.");
            return await work(_memory);
        }
    }

    // The email itself is nobody's business in a cache.
    private static string NameOf(string email) =>
        Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(email.Trim().ToLowerInvariant())));
}
